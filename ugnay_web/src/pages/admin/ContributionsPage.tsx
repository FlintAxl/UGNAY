import React, { useEffect, useMemo, useState } from 'react';
import {
  listContributions,
  listEligibleMembers,
  parseApiError,
  recordContribution,
  voidContribution,
} from '../../api/client';
import type {
  ContributionRecord,
  ContributionStatus,
  EligibleMemberSummary,
} from '../../types';
import { StatusPill } from '../../components/common/StatusPill';
import { Modal } from '../../components/common/Modal';
import { EmptyState } from '../../components/common/EmptyState';
import {
  AlertCircle,
  Ban,
  CheckCircle2,
  Plus,
  Printer,
  Receipt,
  RefreshCw,
  Search,
  Users,
  Wallet,
} from 'lucide-react';

type MainTab = 'MEMBERS' | 'RECEIPTS';
type MemberWeekFilter = 'ALL' | 'UNPAID' | 'PAID';
type ReceiptFilter = 'ALL' | ContributionStatus;

function todayPhIso(): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Manila' }).format(new Date());
}

function formatPeso(raw: string | number): string {
  const num = typeof raw === 'number' ? raw : Number.parseFloat(raw);
  if (!Number.isFinite(num)) return '0.00';
  return num.toLocaleString('en-PH', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
}

function formatDate(raw: string): string {
  const dt = new Date(raw);
  if (Number.isNaN(dt.getTime())) return raw;
  return dt.toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
  });
}

function formatDateTime(raw: string): string {
  const dt = new Date(raw);
  if (Number.isNaN(dt.getTime())) return raw;
  return dt.toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  });
}

function computeSplitCentavos(amountStr: string): {
  total: string;
  sc: string;
  sav: string;
  ut: string;
} | null {
  const val = Number.parseFloat(amountStr);
  if (!Number.isFinite(val) || val < 100 || val > 300) return null;
  const total = Math.round(val * 100);
  const sc = Math.floor((total * 20 + 50) / 100);
  const sav = Math.floor((total * 30 + 50) / 100);
  const ut = total - sc - sav;
  const fmt = (c: number) => (c / 100).toFixed(2);
  return { total: fmt(total), sc: fmt(sc), sav: fmt(sav), ut: fmt(ut) };
}

export const ContributionsPage: React.FC = () => {
  const [tab, setTab] = useState<MainTab>('MEMBERS');

  const [members, setMembers] = useState<EligibleMemberSummary[]>([]);
  const [receipts, setReceipts] = useState<ContributionRecord[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const [search, setSearch] = useState('');
  const [memberFilter, setMemberFilter] = useState<MemberWeekFilter>('ALL');
  const [receiptFilter, setReceiptFilter] = useState<ReceiptFilter>('ALL');

  // Record payment modal
  const [recordTarget, setRecordTarget] = useState<EligibleMemberSummary | null>(null);
  const [amountInput, setAmountInput] = useState('100');
  const [paidDate, setPaidDate] = useState(todayPhIso());
  const [notes, setNotes] = useState('');
  const [recordError, setRecordError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  // Receipt detail & void modals
  const [activeReceipt, setActiveReceipt] = useState<ContributionRecord | null>(null);
  const [voidTarget, setVoidTarget] = useState<ContributionRecord | null>(null);
  const [voidReason, setVoidReason] = useState('');
  const [voidError, setVoidError] = useState<string | null>(null);
  const [voiding, setVoiding] = useState(false);

  const loadData = async () => {
    setLoading(true);
    setError(null);
    try {
      const [memberData, receiptData] = await Promise.all([
        listEligibleMembers(),
        listContributions(),
      ]);
      setMembers(memberData);
      setReceipts(receiptData);
    } catch (err) {
      setError(parseApiError(err).message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const totals = useMemo(() => {
    let sc = 0;
    let sav = 0;
    let ut = 0;
    let paidThisWeek = 0;
    for (const m of members) {
      sc += Number.parseFloat(m.share_capital_total) || 0;
      sav += Number.parseFloat(m.savings_total) || 0;
      ut += Number.parseFloat(m.united_tulong_total) || 0;
      if (m.paid_this_week) paidThisWeek += 1;
    }
    return {
      totalMembers: members.length,
      paidThisWeek,
      unpaidThisWeek: Math.max(0, members.length - paidThisWeek),
      sc,
      sav,
      ut,
      weekLabel: members[0]?.current_week_label ?? '',
    };
  }, [members]);

  const filteredMembers = useMemo(() => {
    const q = search.trim().toLowerCase();
    return members.filter((m) => {
      if (memberFilter === 'PAID' && !m.paid_this_week) return false;
      if (memberFilter === 'UNPAID' && m.paid_this_week) return false;
      if (!q) return true;
      return (
        m.full_name.toLowerCase().includes(q) ||
        m.email.toLowerCase().includes(q)
      );
    });
  }, [members, memberFilter, search]);

  const filteredReceipts = useMemo(() => {
    const q = search.trim().toLowerCase();
    return receipts.filter((r) => {
      if (receiptFilter !== 'ALL' && r.status !== receiptFilter) return false;
      if (!q) return true;
      return (
        r.receipt_no.toLowerCase().includes(q) ||
        r.member_name.toLowerCase().includes(q) ||
        r.member_email.toLowerCase().includes(q)
      );
    });
  }, [receipts, receiptFilter, search]);

  const openRecordModal = (member: EligibleMemberSummary) => {
    setRecordTarget(member);
    setAmountInput('100');
    setPaidDate(todayPhIso());
    setNotes('');
    setRecordError(null);
  };

  const handleRecordSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!recordTarget) return;
    const split = computeSplitCentavos(amountInput);
    if (!split) {
      setRecordError('Amount must be between ₱100.00 and ₱300.00.');
      return;
    }

    setSubmitting(true);
    setRecordError(null);
    try {
      const created = await recordContribution({
        member_id: recordTarget.id,
        amount: split.total,
        paid_date: paidDate,
        notes,
      });
      setRecordTarget(null);
      setFeedback({
        type: 'success',
        message: `Posted receipt ${created.receipt_no} (₱${formatPeso(created.amount)}) for ${created.member_name}.`,
      });
      setActiveReceipt(created);
      await loadData();
    } catch (err) {
      setRecordError(parseApiError(err).message);
    } finally {
      setSubmitting(false);
    }
  };

  const openVoidModal = (receipt: ContributionRecord) => {
    setVoidTarget(receipt);
    setVoidReason('');
    setVoidError(null);
  };

  const handleVoidSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!voidTarget) return;
    if (voidReason.trim().length < 3) {
      setVoidError('Please enter a reason (at least 3 characters).');
      return;
    }

    setVoiding(true);
    setVoidError(null);
    try {
      const updated = await voidContribution(voidTarget.id, voidReason.trim());
      setVoidTarget(null);
      if (activeReceipt?.id === updated.id) {
        setActiveReceipt(updated);
      }
      setFeedback({
        type: 'success',
        message: `Receipt ${updated.receipt_no} has been voided.`,
      });
      await loadData();
    } catch (err) {
      setVoidError(parseApiError(err).message);
    } finally {
      setVoiding(false);
    }
  };

  const splitPreview = computeSplitCentavos(amountInput);

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">
            Weekly Contributions &amp; Share Capital
          </h1>
          <p className="text-sm text-[#6B7280] mt-1">
            Post cashier-audited weekly payments (₱100–₱300) for Fully Pledged members and issue digital receipts.
            {totals.weekLabel ? ` Current week: ${totals.weekLabel}.` : ''}
          </p>
        </div>
        <button
          onClick={loadData}
          disabled={loading}
          className="inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-white border border-[#EEF0F3] text-sm font-medium text-[#111827] hover:bg-[#F8FAFC] transition-colors self-start"
        >
          <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin' : ''}`} />
          Refresh
        </button>
      </div>

      {/* Feedback Banner */}
      {feedback && (
        <div
          className={`flex items-center justify-between gap-3 rounded-2xl px-4 py-3 text-sm border ${
            feedback.type === 'success'
              ? 'bg-[#ECFDF3] border-green-200 text-[#16A34A]'
              : 'bg-[#FEF2F2] border-red-200 text-[#EF4444]'
          }`}
        >
          <div className="flex items-center gap-2.5">
            {feedback.type === 'success' ? (
              <CheckCircle2 className="w-4 h-4 shrink-0" />
            ) : (
              <AlertCircle className="w-4 h-4 shrink-0" />
            )}
            <span>{feedback.message}</span>
          </div>
          <button
            onClick={() => setFeedback(null)}
            className="text-xs font-semibold underline"
          >
            Dismiss
          </button>
        </div>
      )}

      {/* KPI Summary Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-white rounded-2xl border border-[#EEF0F3] p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
            <span>Fully Pledged</span>
            <Users className="w-4 h-4 text-[#1D4ED8]" />
          </div>
          <div className="mt-2 text-2xl font-bold text-[#111827]">
            {totals.totalMembers}
          </div>
          <p className="mt-1 text-xs text-[#6B7280]">
            {totals.paidThisWeek} paid &bull; {totals.unpaidThisWeek} unpaid this week
          </p>
        </div>

        <div className="bg-white rounded-2xl border border-[#EEF0F3] p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
            <span>Share Capital (20%)</span>
            <Wallet className="w-4 h-4 text-[#4F46E5]" />
          </div>
          <div className="mt-2 text-2xl font-bold text-[#111827]">
            ₱{formatPeso(totals.sc)}
          </div>
          <p className="mt-1 text-xs text-[#6B7280]">Accumulated member equity</p>
        </div>

        <div className="bg-white rounded-2xl border border-[#EEF0F3] p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
            <span>Savings (30%)</span>
            <Wallet className="w-4 h-4 text-[#16A34A]" />
          </div>
          <div className="mt-2 text-2xl font-bold text-[#111827]">
            ₱{formatPeso(totals.sav)}
          </div>
          <p className="mt-1 text-xs text-[#6B7280]">Member weekly savings fund</p>
        </div>

        <div className="bg-white rounded-2xl border border-[#EEF0F3] p-5">
          <div className="flex items-center justify-between text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
            <span>United Tulong (50%)</span>
            <Wallet className="w-4 h-4 text-[#D97706]" />
          </div>
          <div className="mt-2 text-2xl font-bold text-[#111827]">
            ₱{formatPeso(totals.ut)}
          </div>
          <p className="mt-1 text-xs text-[#6B7280]">Mutual aid contributions</p>
        </div>
      </div>

      {/* Controls: Tabs + Search + Filter */}
      <div className="bg-white rounded-2xl border border-[#EEF0F3] p-4 flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
        <div className="flex items-center gap-2">
          <button
            onClick={() => setTab('MEMBERS')}
            className={`inline-flex items-center gap-2 px-4 py-2 rounded-xl text-sm font-semibold transition-colors ${
              tab === 'MEMBERS'
                ? 'bg-[#EEF2FF] text-[#1D4ED8]'
                : 'text-[#6B7280] hover:bg-[#F3F4F6]'
            }`}
          >
            <Users className="w-4 h-4" />
            Members ({members.length})
          </button>
          <button
            onClick={() => setTab('RECEIPTS')}
            className={`inline-flex items-center gap-2 px-4 py-2 rounded-xl text-sm font-semibold transition-colors ${
              tab === 'RECEIPTS'
                ? 'bg-[#EEF2FF] text-[#1D4ED8]'
                : 'text-[#6B7280] hover:bg-[#F3F4F6]'
            }`}
          >
            <Receipt className="w-4 h-4" />
            Receipts &amp; History ({receipts.length})
          </button>
        </div>

        <div className="flex flex-col sm:flex-row sm:items-center gap-3">
          <div className="relative">
            <Search className="w-4 h-4 text-[#9CA3AF] absolute left-3 top-2.5" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder={
                tab === 'MEMBERS'
                  ? 'Search member name or email...'
                  : 'Search receipt no. or member...'
              }
              className="w-full sm:w-64 rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] pl-9 pr-3 py-2 text-sm focus:border-[#1D4ED8] focus:bg-white focus:outline-none"
            />
          </div>

          {tab === 'MEMBERS' ? (
            <div className="flex items-center gap-1.5">
              {(['ALL', 'UNPAID', 'PAID'] as MemberWeekFilter[]).map((f) => (
                <button
                  key={f}
                  onClick={() => setMemberFilter(f)}
                  className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors ${
                    memberFilter === f
                      ? 'bg-[#1D4ED8] text-white'
                      : 'bg-[#F3F4F6] text-[#6B7280] hover:text-[#111827]'
                  }`}
                >
                  {f === 'ALL' ? 'All' : f === 'UNPAID' ? 'Unpaid' : 'Paid'}
                </button>
              ))}
            </div>
          ) : (
            <div className="flex items-center gap-1.5">
              {(['ALL', 'POSTED', 'VOIDED'] as ReceiptFilter[]).map((f) => (
                <button
                  key={f}
                  onClick={() => setReceiptFilter(f)}
                  className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors ${
                    receiptFilter === f
                      ? 'bg-[#1D4ED8] text-white'
                      : 'bg-[#F3F4F6] text-[#6B7280] hover:text-[#111827]'
                  }`}
                >
                  {f === 'ALL' ? 'All' : f === 'POSTED' ? 'Posted' : 'Voided'}
                </button>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Content */}
      {error ? (
        <div className="bg-[#FEF2F2] border border-red-200 text-[#EF4444] rounded-2xl p-6 text-sm flex items-center gap-3">
          <AlertCircle className="w-5 h-5 shrink-0" />
          <span>{error}</span>
        </div>
      ) : loading ? (
        <div className="bg-white rounded-2xl border border-[#EEF0F3] p-12 flex justify-center">
          <div className="w-7 h-7 border-3 border-[#1D4ED8] border-t-transparent rounded-full animate-spin" />
        </div>
      ) : tab === 'MEMBERS' ? (
        filteredMembers.length === 0 ? (
          <EmptyState
            icon={<Users className="h-10 w-10 stroke-[1.5]" />}
            title="No matching fully pledged members"
            subtitle="Only active Fully Pledged members are eligible for weekly contributions."
          />
        ) : (
          <div className="bg-white rounded-2xl border border-[#EEF0F3] overflow-hidden">
            <div className="overflow-x-auto">
              <table className="min-w-full divide-y divide-[#EEF0F3] text-sm">
                <thead className="bg-[#F8FAFC] text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
                  <tr>
                    <th className="px-5 py-3.5 text-left">Member</th>
                    <th className="px-4 py-3.5 text-right">Share Capital</th>
                    <th className="px-4 py-3.5 text-right">Savings</th>
                    <th className="px-4 py-3.5 text-right">United Tulong</th>
                    <th className="px-4 py-3.5 text-right">Total Paid</th>
                    <th className="px-4 py-3.5 text-center">This Week</th>
                    <th className="px-5 py-3.5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#EEF0F3]">
                  {filteredMembers.map((m) => (
                    <tr key={m.id} className="hover:bg-[#F8FAFC] transition-colors">
                      <td className="px-5 py-4">
                        <div className="font-semibold text-[#111827]">{m.full_name}</div>
                        <div className="text-xs text-[#6B7280]">{m.email}</div>
                      </td>
                      <td className="px-4 py-4 text-right font-semibold text-[#111827]">
                        ₱{formatPeso(m.share_capital_total)}
                      </td>
                      <td className="px-4 py-4 text-right text-[#111827]">
                        ₱{formatPeso(m.savings_total)}
                      </td>
                      <td className="px-4 py-4 text-right text-[#111827]">
                        ₱{formatPeso(m.united_tulong_total)}
                      </td>
                      <td className="px-4 py-4 text-right">
                        <div className="font-medium text-[#111827]">
                          ₱{formatPeso(m.total_contributed)}
                        </div>
                        <div className="text-[11px] text-[#6B7280]">
                          {m.payments_count} payment{m.payments_count === 1 ? '' : 's'}
                        </div>
                      </td>
                      <td className="px-4 py-4 text-center">
                        <StatusPill
                          label={m.paid_this_week ? 'Paid' : 'Unpaid'}
                          tone={m.paid_this_week ? 'success' : 'neutral'}
                        />
                      </td>
                      <td className="px-5 py-4 text-right">
                        <button
                          onClick={() => openRecordModal(m)}
                          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold transition-colors"
                        >
                          <Plus className="w-3.5 h-3.5" />
                          Record Payment
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )
      ) : filteredReceipts.length === 0 ? (
        <EmptyState
          icon={<Receipt className="h-10 w-10 stroke-[1.5]" />}
          title="No contribution receipts yet"
          subtitle="Posted weekly contribution receipts will appear here."
        />
      ) : (
        <div className="bg-white rounded-2xl border border-[#EEF0F3] overflow-hidden">
          <div className="overflow-x-auto">
            <table className="min-w-full divide-y divide-[#EEF0F3] text-sm">
              <thead className="bg-[#F8FAFC] text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
                <tr>
                  <th className="px-5 py-3.5 text-left">Receipt No.</th>
                  <th className="px-4 py-3.5 text-left">Member</th>
                  <th className="px-4 py-3.5 text-left">Paid Date &amp; Week</th>
                  <th className="px-4 py-3.5 text-right">Amount &amp; Split</th>
                  <th className="px-4 py-3.5 text-left">Recorded By</th>
                  <th className="px-4 py-3.5 text-center">Status</th>
                  <th className="px-5 py-3.5 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#EEF0F3]">
                {filteredReceipts.map((r) => {
                  const voided = r.status === 'VOIDED';
                  return (
                    <tr key={r.id} className="hover:bg-[#F8FAFC] transition-colors">
                      <td className="px-5 py-4 font-mono text-xs font-semibold text-[#111827]">
                        {r.receipt_no}
                      </td>
                      <td className="px-4 py-4">
                        <div className="font-semibold text-[#111827]">{r.member_name}</div>
                        <div className="text-xs text-[#6B7280]">{r.member_email}</div>
                      </td>
                      <td className="px-4 py-4">
                        <div className="text-[#111827]">{formatDate(r.paid_date)}</div>
                        <div className="text-xs text-[#6B7280]">{r.week_label}</div>
                      </td>
                      <td className="px-4 py-4 text-right">
                        <div
                          className={`font-bold ${
                            voided ? 'line-through text-[#9CA3AF]' : 'text-[#111827]'
                          }`}
                        >
                          ₱{formatPeso(r.amount)}
                        </div>
                        <div className="text-[11px] text-[#6B7280]">
                          SC ₱{formatPeso(r.share_capital)} / Sav ₱{formatPeso(r.savings)} / UT ₱{formatPeso(r.united_tulong)}
                        </div>
                      </td>
                      <td className="px-4 py-4 text-xs text-[#6B7280]">
                        {r.recorded_by_name}
                      </td>
                      <td className="px-4 py-4 text-center">
                        <StatusPill
                          label={voided ? 'Voided' : 'Posted'}
                          tone={voided ? 'danger' : 'success'}
                        />
                      </td>
                      <td className="px-5 py-4 text-right">
                        <div className="inline-flex items-center gap-2">
                          <button
                            onClick={() => setActiveReceipt(r)}
                            className="px-3 py-1.5 rounded-lg border border-[#EEF0F3] bg-white hover:bg-[#F3F4F6] text-xs font-semibold text-[#111827]"
                          >
                            View Receipt
                          </button>
                          {!voided && (
                            <button
                              onClick={() => openVoidModal(r)}
                              className="p-1.5 rounded-lg text-[#EF4444] hover:bg-[#FEF2F2]"
                              title="Void receipt"
                            >
                              <Ban className="w-4 h-4" />
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Record Payment Modal */}
      <Modal
        isOpen={!!recordTarget}
        onClose={() => setRecordTarget(null)}
        title="Record Weekly Contribution"
        maxWidth="md"
      >
        {recordTarget && (
          <form onSubmit={handleRecordSubmit} className="space-y-4">
            <div className="rounded-xl bg-[#F8FAFC] border border-[#EEF0F3] p-3.5">
              <div className="text-sm font-semibold text-[#111827]">
                {recordTarget.full_name}
              </div>
              <div className="text-xs text-[#6B7280]">{recordTarget.email}</div>
            </div>

            {recordError && (
              <div className="flex items-start gap-2.5 rounded-xl bg-[#FEF2F2] border border-red-200 p-3 text-xs text-[#EF4444]">
                <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
                <span>{recordError}</span>
              </div>
            )}

            <div>
              <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                Quick Select Amount
              </label>
              <div className="flex flex-wrap gap-2">
                {['100', '150', '200', '250', '300'].map((preset) => (
                  <button
                    key={preset}
                    type="button"
                    onClick={() => setAmountInput(preset)}
                    className={`px-3 py-1.5 rounded-xl text-xs font-semibold border transition-colors ${
                      amountInput === preset
                        ? 'bg-[#EEF2FF] border-[#1D4ED8] text-[#1D4ED8]'
                        : 'bg-white border-[#EEF0F3] text-[#111827] hover:bg-[#F8FAFC]'
                    }`}
                  >
                    ₱{preset}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                Weekly Amount (₱100 – ₱300)
              </label>
              <input
                type="number"
                step="0.01"
                min="100"
                max="300"
                required
                value={amountInput}
                onChange={(e) => setAmountInput(e.target.value)}
                className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-sm focus:border-[#1D4ED8] focus:bg-white focus:outline-none"
              />
            </div>

            <div>
              <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                Payment Date
              </label>
              <input
                type="date"
                required
                max={todayPhIso()}
                value={paidDate}
                onChange={(e) => setPaidDate(e.target.value)}
                className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-sm focus:border-[#1D4ED8] focus:bg-white focus:outline-none"
              />
            </div>

            <div>
              <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                Notes (Optional)
              </label>
              <textarea
                rows={2}
                maxLength={300}
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
                placeholder="Audited by cashier"
                className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2 text-sm focus:border-[#1D4ED8] focus:bg-white focus:outline-none"
              />
            </div>

            {splitPreview && (
              <div className="rounded-xl bg-[#EEF2FF] p-4 space-y-1.5">
                <div className="text-[11px] font-bold uppercase tracking-wider text-[#1D4ED8]">
                  Automatic Split Preview (20% / 30% / 50%)
                </div>
                <div className="flex justify-between text-sm">
                  <span className="text-[#4B5563]">Share Capital (20%)</span>
                  <span className="font-semibold text-[#111827]">₱{formatPeso(splitPreview.sc)}</span>
                </div>
                <div className="flex justify-between text-sm">
                  <span className="text-[#4B5563]">Savings (30%)</span>
                  <span className="font-semibold text-[#111827]">₱{formatPeso(splitPreview.sav)}</span>
                </div>
                <div className="flex justify-between text-sm">
                  <span className="text-[#4B5563]">United Tulong (50%)</span>
                  <span className="font-semibold text-[#111827]">₱{formatPeso(splitPreview.ut)}</span>
                </div>
              </div>
            )}

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setRecordTarget(null)}
                className="px-4 py-2 rounded-xl border border-[#EEF0F3] text-sm font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
              >
                Cancel
              </button>
              <button
                type="submit"
                disabled={submitting || !splitPreview}
                className="px-4 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] disabled:bg-gray-300 text-white text-sm font-semibold"
              >
                {submitting ? 'Posting...' : 'Post Payment & Issue Receipt'}
              </button>
            </div>
          </form>
        )}
      </Modal>

      {/* Receipt Detail & Print Modal */}
      <Modal
        isOpen={!!activeReceipt}
        onClose={() => setActiveReceipt(null)}
        title="Contribution Receipt"
        maxWidth="md"
      >
        {activeReceipt && (
          <div className="space-y-4">
            <div className="printable-receipt rounded-2xl border border-[#EEF0F3] p-5 space-y-4">
              <div className="text-center border-b border-[#EEF0F3] pb-3">
                <div className="text-xs font-bold tracking-wider uppercase text-[#1D4ED8]">
                  PRIC Multipurpose Cooperative (2000)
                </div>
                <div className="text-[11px] text-[#6B7280]">
                  Barangay Pinagdanlayan, Dolores, Quezon
                </div>
                <div className="mt-2 text-base font-bold text-[#111827]">
                  {activeReceipt.status === 'VOIDED'
                    ? 'CONTRIBUTION RECEIPT (VOIDED)'
                    : 'WEEKLY CONTRIBUTION RECEIPT'}
                </div>
              </div>

              <div className="flex items-center justify-between text-sm">
                <div>
                  <div className="text-xs text-[#6B7280]">Receipt Number</div>
                  <div className="font-mono font-bold text-[#111827]">
                    {activeReceipt.receipt_no}
                  </div>
                </div>
                <StatusPill
                  label={activeReceipt.status === 'VOIDED' ? 'Voided' : 'Posted'}
                  tone={activeReceipt.status === 'VOIDED' ? 'danger' : 'success'}
                />
              </div>

              <div className="space-y-1.5 text-sm border-t border-[#EEF0F3] pt-3">
                <div className="flex justify-between">
                  <span className="text-[#6B7280]">Member</span>
                  <span className="font-semibold text-[#111827]">{activeReceipt.member_name}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#6B7280]">Payment Date</span>
                  <span className="text-[#111827]">{formatDate(activeReceipt.paid_date)}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#6B7280]">Covered Week</span>
                  <span className="text-[#111827]">{activeReceipt.week_label}</span>
                </div>
              </div>

              <div className="rounded-xl bg-[#F8FAFC] p-3.5 space-y-1.5 text-sm">
                <div className="flex justify-between">
                  <span className="text-[#6B7280]">Share Capital (20%)</span>
                  <span className="font-semibold">₱{formatPeso(activeReceipt.share_capital)}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#6B7280]">Savings (30%)</span>
                  <span className="font-semibold">₱{formatPeso(activeReceipt.savings)}</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-[#6B7280]">United Tulong (50%)</span>
                  <span className="font-semibold">₱{formatPeso(activeReceipt.united_tulong)}</span>
                </div>
                <div className="border-t border-[#EEF0F3] pt-2 mt-2 flex justify-between text-base font-bold text-[#111827]">
                  <span>Total Paid</span>
                  <span className={activeReceipt.status === 'VOIDED' ? 'line-through text-[#EF4444]' : ''}>
                    ₱{formatPeso(activeReceipt.amount)}
                  </span>
                </div>
              </div>

              <div className="space-y-1 text-xs text-[#6B7280] border-t border-[#EEF0F3] pt-3">
                <div className="flex justify-between">
                  <span>Recorded By</span>
                  <span className="text-[#111827] font-medium">{activeReceipt.recorded_by_name}</span>
                </div>
                <div className="flex justify-between">
                  <span>Recorded At</span>
                  <span>{formatDateTime(activeReceipt.recorded_at)}</span>
                </div>
                {activeReceipt.notes && (
                  <div className="flex justify-between gap-4">
                    <span>Notes</span>
                    <span className="text-right text-[#111827]">{activeReceipt.notes}</span>
                  </div>
                )}
                {activeReceipt.status === 'VOIDED' && (
                  <div className="mt-2 rounded-lg bg-[#FEF2F2] p-2.5 text-[#EF4444]">
                    <div>
                      Voided by {activeReceipt.voided_by_name || '-'}
                      {activeReceipt.voided_at ? ` on ${formatDateTime(activeReceipt.voided_at)}` : ''}
                    </div>
                    <div>Reason: {activeReceipt.void_reason || '-'}</div>
                  </div>
                )}
              </div>
            </div>

            <div className="no-print flex items-center justify-between pt-2">
              {activeReceipt.status === 'POSTED' ? (
                <button
                  type="button"
                  onClick={() => openVoidModal(activeReceipt)}
                  className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl text-xs font-semibold text-[#EF4444] hover:bg-[#FEF2F2]"
                >
                  <Ban className="w-4 h-4" />
                  Void Receipt
                </button>
              ) : (
                <span />
              )}
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => window.print()}
                  className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-sm font-semibold"
                >
                  <Printer className="w-4 h-4" />
                  Print Receipt
                </button>
              </div>
            </div>
          </div>
        )}
      </Modal>

      {/* Void Confirmation Modal */}
      <Modal
        isOpen={!!voidTarget}
        onClose={() => setVoidTarget(null)}
        title="Void Contribution Receipt"
        maxWidth="sm"
      >
        {voidTarget && (
          <form onSubmit={handleVoidSubmit} className="space-y-4">
            <p className="text-sm text-[#6B7280]">
              Voiding <span className="font-semibold text-[#111827]">{voidTarget.receipt_no}</span> (₱
              {formatPeso(voidTarget.amount)}) removes it from {voidTarget.member_name}&apos;s balances and reopens{' '}
              {voidTarget.week_label}.
            </p>

            {voidError && (
              <div className="rounded-xl bg-[#FEF2F2] border border-red-200 p-3 text-xs text-[#EF4444]">
                {voidError}
              </div>
            )}

            <div>
              <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                Reason for Voiding
              </label>
              <textarea
                rows={3}
                required
                minLength={3}
                value={voidReason}
                onChange={(e) => setVoidReason(e.target.value)}
                placeholder="e.g. Wrong amount entered"
                className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2 text-sm focus:border-[#EF4444] focus:bg-white focus:outline-none"
              />
            </div>

            <div className="flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setVoidTarget(null)}
                className="px-4 py-2 rounded-xl border border-[#EEF0F3] text-sm font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
              >
                Cancel
              </button>
              <button
                type="submit"
                disabled={voiding}
                className="px-4 py-2 rounded-xl bg-[#EF4444] hover:bg-red-600 disabled:bg-gray-300 text-white text-sm font-semibold"
              >
                {voiding ? 'Voiding...' : 'Confirm Void'}
              </button>
            </div>
          </form>
        )}
      </Modal>
    </div>
  );
};
