import React, { useEffect, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { listPmes, getPmes, approvePmes, rejectPmes, parseApiError } from '../../api/client';
import type {
  PmesApplicationDetail,
  PmesApplicationSummary,
  PmesEducationEntry,
  PmesStatus,
} from '../../types';
import { StatusPill } from '../../components/common/StatusPill';
import { Modal } from '../../components/common/Modal';
import { EmptyState } from '../../components/common/EmptyState';
import {
  Calendar,
  CheckCircle2,
  XCircle,
  RefreshCw,
  Search,
  X,
  AlertCircle,
  FileSignature,
  Info,
  ExternalLink,
  GraduationCap,
} from 'lucide-react';

const MONTHS_SHORT = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

function val(v?: string | null): string {
  const trimmed = (v ?? '').trim();
  return trimmed || '—';
}

function formatDate(raw?: string | null): string {
  const trimmed = (raw ?? '').trim();
  if (!trimmed) return '—';
  const match = /^(\d{4})-(\d{2})-(\d{2})/.exec(trimmed);
  if (match) {
    const monthIdx = Number(match[2]) - 1;
    const day = Number(match[3]);
    const year = match[1];
    if (monthIdx >= 0 && monthIdx < 12) {
      return `${MONTHS_SHORT[monthIdx]} ${day}, ${year}`;
    }
  }
  const d = new Date(trimmed);
  if (Number.isNaN(d.getTime())) return trimmed;
  return `${MONTHS_SHORT[d.getMonth()]} ${d.getDate()}, ${d.getFullYear()}`;
}

function membershipLabel(v?: string | null): string {
  if (v === 'ASSOCIATE') return 'Associate member';
  if (v === 'FULLY_PLEDGED') return 'Fully pledged member';
  return 'Not set';
}

function eduValue(entry?: PmesEducationEntry | null): string {
  return `${val(entry?.school)} (${val(entry?.year_graduated)})`;
}

const FieldItem: React.FC<{ label: string; value: string; fullWidth?: boolean }> = ({
  label,
  value,
  fullWidth = false,
}) => (
  <div className={fullWidth ? 'sm:col-span-2' : ''}>
    <span className="text-[11px] text-[#6B7280] block">{label}</span>
    <span className="text-xs sm:text-[13px] font-medium text-[#111827] mt-0.5 block break-words">
      {value}
    </span>
  </div>
);

const SectionCard: React.FC<{ title: string; children: React.ReactNode }> = ({ title, children }) => (
  <div className="rounded-xl border border-[#EEF0F3] bg-white p-4">
    <h4 className="text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-3">{title}</h4>
    {children}
  </div>
);

const PMES_FILTERS: { label: string; value: PmesStatus }[] = [
  { label: 'Submitted', value: 'SUBMITTED' },
  { label: 'Approved', value: 'APPROVED' },
  { label: 'Rejected', value: 'REJECTED' },
];

export const PmesPage: React.FC = () => {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const currentStatus = (searchParams.get('status') as PmesStatus) || 'SUBMITTED';

  const [applications, setApplications] = useState<PmesApplicationSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState('');

  // Detail Modal
  const [selectedApp, setSelectedApp] = useState<PmesApplicationDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);

  // Reject Modal
  const [rejectOpen, setRejectOpen] = useState(false);
  const [rejectReason, setRejectReason] = useState('');
  const [actionLoading, setActionLoading] = useState(false);

  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const loadData = async (status: string) => {
    setLoading(true);
    setError(null);
    try {
      const data = await listPmes(status);
      setApplications(data);
    } catch (err) {
      setError(parseApiError(err).message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData(currentStatus);
  }, [currentStatus]);

  const handleSelectApp = async (id: string) => {
    setDetailLoading(true);
    setFeedback(null);
    try {
      const detail = await getPmes(id);
      setSelectedApp(detail);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setDetailLoading(false);
    }
  };

  const handleApprove = async () => {
    if (!selectedApp) return;
    setActionLoading(true);
    try {
      await approvePmes(selectedApp.id);
      setFeedback({
        type: 'success',
        message: `PMES Application ${selectedApp.reference_no || ''} approved successfully.`,
      });
      setSelectedApp(null);
      loadData(currentStatus);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  const handleReject = async () => {
    if (!selectedApp || !rejectReason.trim()) return;
    setActionLoading(true);
    try {
      await rejectPmes(selectedApp.id, rejectReason.trim());
      setFeedback({
        type: 'success',
        message: `PMES Application ${selectedApp.reference_no || ''} was declined.`,
      });
      setRejectOpen(false);
      setSelectedApp(null);
      loadData(currentStatus);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  const filtered = applications.filter((a) => {
    const q = search.toLowerCase();
    return (
      (a.reference_no && a.reference_no.toLowerCase().includes(q)) ||
      (a.full_name && a.full_name.toLowerCase().includes(q)) ||
      (a.email && a.email.toLowerCase().includes(q))
    );
  });

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#111827]">PMES Applications</h1>
          <p className="text-sm text-[#6B7280]">
            Review pre-membership education seminar forms and applicant drawn signatures.
          </p>
        </div>

        <button
          onClick={() => loadData(currentStatus)}
          disabled={loading}
          className="self-start inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-white border border-[#EEF0F3] hover:border-[#1D4ED8] text-xs font-semibold text-[#111827] shadow-2xs transition-colors"
        >
          <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin text-[#1D4ED8]' : ''}`} />
          Refresh
        </button>
      </div>

      {feedback && (
        <div
          className={`flex items-center gap-3 p-4 rounded-xl border text-sm ${
            feedback.type === 'success'
              ? 'bg-[#ECFDF3] border-green-200 text-[#16A34A]'
              : 'bg-[#FEF2F2] border-red-200 text-[#EF4444]'
          }`}
        >
          {feedback.type === 'success' ? (
            <CheckCircle2 className="w-5 h-5 shrink-0" />
          ) : (
            <AlertCircle className="w-5 h-5 shrink-0" />
          )}
          <span>{feedback.message}</span>
        </div>
      )}

      {/* Filter Tabs & Search */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div className="flex items-center gap-1.5 p-1 bg-white rounded-2xl border border-[#EEF0F3]">
          {PMES_FILTERS.map((f) => (
            <button
              key={f.value}
              onClick={() => setSearchParams({ status: f.value })}
              className={`px-4 py-2 rounded-xl text-xs font-semibold transition-all ${
                currentStatus === f.value
                  ? 'bg-[#1D4ED8] text-white shadow-xs'
                  : 'text-[#6B7280] hover:text-[#111827]'
              }`}
            >
              {f.label}
            </button>
          ))}
        </div>

        <div className="relative w-full md:w-72">
          <Search className="absolute left-3.5 top-2.5 w-4 h-4 text-[#9CA3AF]" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search reference # or name..."
            className="w-full pl-10 pr-4 py-2 text-xs rounded-xl bg-white border border-[#EEF0F3] focus:border-[#1D4ED8] focus:outline-none"
          />
        </div>
      </div>

      {/* List */}
      {loading ? (
        <div className="space-y-3">
          {[1, 2, 3, 4].map((i) => (
            <div key={i} className="h-18 rounded-2xl bg-white border border-[#EEF0F3] animate-pulse" />
          ))}
        </div>
      ) : error ? (
        <EmptyState
          title="Could not load PMES applications"
          subtitle={error}
          action={
            <button
              onClick={() => loadData(currentStatus)}
              className="px-4 py-2 bg-[#1D4ED8] text-white text-xs font-semibold rounded-xl"
            >
              Retry
            </button>
          }
        />
      ) : filtered.length === 0 ? (
        <EmptyState
          title={`No ${currentStatus.toLowerCase()} applications`}
          subtitle="There are currently no records in this PMES review queue."
        />
      ) : (
        <div className="bg-white rounded-2xl border border-[#EEF0F3] divide-y divide-[#EEF0F3] overflow-hidden shadow-2xs">
          {filtered.map((a) => (
            <div
              key={a.id}
              onClick={() => handleSelectApp(a.id)}
              className="p-4 hover:bg-[#F8FAFC] cursor-pointer transition-colors flex items-center justify-between gap-4"
            >
              <div className="flex items-center gap-3.5">
                <div className="w-10 h-10 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8] shrink-0">
                  <FileSignature className="w-5 h-5" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-semibold text-[#111827]">
                      {a.full_name || a.email}
                    </span>
                    {a.reference_no && (
                      <span className="text-xs px-2 py-0.5 rounded-md bg-[#F3F4F6] text-[#6B7280] font-mono">
                        {a.reference_no}
                      </span>
                    )}
                  </div>
                  <div className="flex items-center gap-2 text-xs text-[#6B7280] mt-0.5">
                    <Calendar className="w-3.5 h-3.5 text-[#9CA3AF]" />
                    <span>Preferred Saturday: {a.schedule_date || 'Not selected'}</span>
                  </div>
                </div>
              </div>

              <div className="flex items-center gap-3">
                <StatusPill
                  label={a.status}
                  tone={a.status === 'APPROVED' ? 'success' : a.status === 'REJECTED' ? 'danger' : 'info'}
                />
                <span className="text-[11px] text-[#9CA3AF] hidden sm:inline">
                  {a.created_at ? new Date(a.created_at).toLocaleDateString() : '—'}
                </span>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* PMES Detail Modal */}
      <Modal
        isOpen={!!selectedApp || detailLoading}
        onClose={() => setSelectedApp(null)}
        title={selectedApp ? `PMES Application: ${selectedApp.reference_no || 'Details'}` : 'Loading...'}
        maxWidth="2xl"
      >
        {detailLoading || !selectedApp ? (
          <div className="py-12 flex justify-center">
            <RefreshCw className="w-6 h-6 animate-spin text-[#1D4ED8]" />
          </div>
        ) : (
          <div className="space-y-4">
            {/* Header Summary */}
            <div className="flex flex-wrap items-center justify-between gap-3 p-4 bg-[#F8FAFC] rounded-xl border border-[#EEF0F3]">
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-full bg-[#EEF2FF] text-[#1D4ED8] flex items-center justify-center shrink-0">
                  <GraduationCap className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="text-base font-bold text-[#111827]">
                    {selectedApp.applicant?.full_name?.trim() ||
                      `${selectedApp.first_name} ${selectedApp.last_name}`.trim() ||
                      'PMES applicant'}
                  </h3>
                  <p className="text-xs text-[#6B7280]">
                    {val(selectedApp.reference_no)} &middot; {formatDate(selectedApp.schedule_date)}
                  </p>
                </div>
              </div>

              <StatusPill
                label={selectedApp.status}
                tone={
                  selectedApp.status === 'APPROVED'
                    ? 'success'
                    : selectedApp.status === 'REJECTED'
                    ? 'danger'
                    : 'info'
                }
              />
            </div>

            {/* 1. Application */}
            <SectionCard title="Application">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <FieldItem label="Schedule" value={val(selectedApp.schedule_date)} />
                <FieldItem label="Submitted" value={formatDate(selectedApp.created_at)} />
                <FieldItem label="Venue" value={val(selectedApp.venue)} fullWidth />
              </div>
              {selectedApp.rejection_reason && (
                <div className="mt-3 p-3 bg-red-50 border border-red-200 rounded-xl text-red-700 text-xs">
                  <span className="font-semibold">Rejection reason:</span>
                  <p className="mt-1">{selectedApp.rejection_reason}</p>
                </div>
              )}
            </SectionCard>

            {/* 2. Applicant account */}
            <SectionCard title="Applicant Account">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <FieldItem label="Name" value={val(selectedApp.applicant?.full_name)} />
                <FieldItem label="Email" value={val(selectedApp.applicant?.email)} />
                <FieldItem label="Phone" value={val(selectedApp.applicant?.phone)} />
                <FieldItem label="Account status" value={val(selectedApp.applicant?.status)} />
                <FieldItem label="Role" value={val(selectedApp.applicant?.role)} />
                <FieldItem
                  label="Membership"
                  value={membershipLabel(selectedApp.applicant?.membership_type)}
                />
              </div>
              {selectedApp.applicant && (
                <div className="mt-3 pt-3 border-t border-[#EEF0F3]">
                  <button
                    type="button"
                    onClick={() => {
                      const status = selectedApp.applicant?.status || 'PENDING';
                      setSelectedApp(null);
                      navigate(`/admin/applicants?status=${status}`);
                    }}
                    className="inline-flex items-center gap-1.5 text-xs font-semibold text-[#1D4ED8] hover:underline"
                  >
                    <ExternalLink className="w-3.5 h-3.5" />
                    Open applicants queue ({selectedApp.applicant.status})
                  </button>
                </div>
              )}
            </SectionCard>

            {/* 3. Personal na Impormasyon */}
            <SectionCard title="Personal na Impormasyon">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <FieldItem label="Uri ng Miyembro" value={val(selectedApp.membership_category)} />
                <FieldItem label="Apelyido" value={val(selectedApp.last_name)} />
                <FieldItem label="Pangalan" value={val(selectedApp.first_name)} />
                <FieldItem label="Panggitnang Pangalan" value={val(selectedApp.middle_name)} />
                <FieldItem label="Tirahan" value={val(selectedApp.address)} fullWidth />
                <FieldItem label="Kapanganakan" value={formatDate(selectedApp.birth_date)} />
                <FieldItem label="Lugar ng Kapanganakan" value={val(selectedApp.birth_place)} />
                <FieldItem label="Civil Status" value={val(selectedApp.civil_status)} />
                <FieldItem label="Kasarian" value={val(selectedApp.sex)} />
                <FieldItem label="Nasyonalidad" value={val(selectedApp.nationality)} />
                <FieldItem label="Telepono" value={val(selectedApp.phone)} />
                <FieldItem label="Relihiyon" value={val(selectedApp.religion)} />
                <FieldItem label="Timbang" value={val(selectedApp.weight)} />
                <FieldItem label="Taas" value={val(selectedApp.height)} />
                <FieldItem label="Trabaho" value={val(selectedApp.occupation)} />
              </div>
            </SectionCard>

            {/* 4. Pamilya */}
            <SectionCard title="Pamilya">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <FieldItem label="Ina" value={val(selectedApp.mother_name)} />
                <FieldItem label="Trabaho ng Ina" value={val(selectedApp.mother_occupation)} />
                <FieldItem label="Ama" value={val(selectedApp.father_name)} />
                <FieldItem label="Trabaho ng Ama" value={val(selectedApp.father_occupation)} />
                <FieldItem label="Asawa" value={val(selectedApp.spouse_name)} />
                <FieldItem label="Trabaho ng Asawa" value={val(selectedApp.spouse_occupation)} />
              </div>
            </SectionCard>

            {/* 5. Mga Benepisyaryo */}
            <SectionCard title="Mga Benepisyaryo">
              {!selectedApp.beneficiaries || selectedApp.beneficiaries.length === 0 ? (
                <p className="text-xs text-[#6B7280]">None listed</p>
              ) : (
                <div className="divide-y divide-[#EEF0F3]">
                  {selectedApp.beneficiaries.map((b, idx) => (
                    <div key={idx} className={idx > 0 ? 'pt-2.5 mt-2.5' : ''}>
                      <div className="text-xs sm:text-[13px] font-semibold text-[#111827]">
                        {val(b.name)}
                      </div>
                      <div className="text-xs text-[#6B7280] mt-0.5">
                        {val(b.relationship)} &middot; {formatDate(b.birth_date)}
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </SectionCard>

            {/* 6. Pinag-aralan at Paaralan */}
            <SectionCard title="Pinag-aralan at Paaralan">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <FieldItem label="Kolehiyo" value={eduValue(selectedApp.education?.college)} />
                <FieldItem label="Bokasyonal" value={eduValue(selectedApp.education?.vocational)} />
                <FieldItem label="Sekondarya" value={eduValue(selectedApp.education?.secondary)} />
                <FieldItem label="Elementarya" value={eduValue(selectedApp.education?.elementary)} />
              </div>
            </SectionCard>

            {/* 7. Pagkakakilanlan */}
            <SectionCard title="Pagkakakilanlan">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <FieldItem label="TIN" value={val(selectedApp.ids?.tin)} />
                <FieldItem label="PAG-IBIG #" value={val(selectedApp.ids?.pagibig)} />
                <FieldItem label="SSS #" value={val(selectedApp.ids?.sss)} />
                <FieldItem label="PHILHEALTH #" value={val(selectedApp.ids?.philhealth)} />
                <FieldItem label="SENIOR ID #" value={val(selectedApp.ids?.senior_id)} />
                <FieldItem label="NATIONAL ID" value={val(selectedApp.ids?.national_id)} />
                <FieldItem label="IBA PA" value={val(selectedApp.ids?.other)} fullWidth />
              </div>
            </SectionCard>

            {/* 8. Pirma */}
            <SectionCard title="Pirma">
              <div className="mb-3">
                <FieldItem label="Pangalan at Pirma" value={val(selectedApp.signature_name)} />
              </div>
              {selectedApp.signature_url ? (
                <div className="h-32 rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] p-2 flex items-center justify-center">
                  <img
                    src={selectedApp.signature_url}
                    alt="Applicant Signature"
                    className="h-full object-contain"
                  />
                </div>
              ) : (
                <p className="text-xs text-[#6B7280]">No signature on file.</p>
              )}
            </SectionCard>

            {/* Actions for SUBMITTED */}
            {selectedApp.status === 'SUBMITTED' && (
              <div className="space-y-3 pt-2 border-t border-[#EEF0F3]">
                <div className="flex items-start gap-2.5 p-3 rounded-xl bg-[#EEF2FF] text-xs text-[#1E40AF]">
                  <Info className="w-4 h-4 shrink-0 mt-0.5 text-[#1D4ED8]" />
                  <span>
                    Approving PMES does not activate the account. Approve the applicant account separately.
                  </span>
                </div>

                <div className="flex items-center justify-end gap-3">
                  <button
                    type="button"
                    onClick={() => setRejectOpen(true)}
                    className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-xl border border-red-200 text-red-600 hover:bg-red-50 text-xs font-semibold transition-colors"
                  >
                    <XCircle className="w-4 h-4" /> Decline Application
                  </button>
                  <button
                    type="button"
                    onClick={handleApprove}
                    disabled={actionLoading}
                    className="inline-flex items-center gap-1.5 px-5 py-2.5 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold shadow-xs transition-colors"
                  >
                    {actionLoading ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <CheckCircle2 className="w-4 h-4" />}
                    Approve Application
                  </button>
                </div>
              </div>
            )}
          </div>
        )}
      </Modal>

      {/* Reject PMES Dialog */}
      <Modal isOpen={rejectOpen} onClose={() => setRejectOpen(false)} title="Decline PMES Application">
        <div className="space-y-4">
          <p className="text-xs text-[#6B7280]">
            State the reason for rejecting application <strong className="text-[#111827]">{selectedApp?.reference_no}</strong>.
            The applicant will be able to edit and resubmit their form.
          </p>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Reason for Decline *
            </label>
            <textarea
              required
              rows={3}
              value={rejectReason}
              onChange={(e) => setRejectReason(e.target.value)}
              placeholder="e.g. Schedule date unavailable, incomplete address details..."
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] p-3 text-xs text-[#111827] focus:border-[#EF4444] focus:outline-none"
            />
          </div>

          <div className="flex justify-end gap-3 pt-3 border-t border-[#EEF0F3]">
            <button
              onClick={() => setRejectOpen(false)}
              className="px-4 py-2 rounded-xl text-xs font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
            >
              Cancel
            </button>
            <button
              onClick={handleReject}
              disabled={actionLoading || !rejectReason.trim()}
              className="inline-flex items-center gap-1.5 px-5 py-2 rounded-xl bg-[#EF4444] hover:bg-red-700 disabled:bg-gray-300 text-white text-xs font-semibold shadow-xs"
            >
              {actionLoading ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <X className="w-3.5 h-3.5" />}
              Confirm Decline
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
};
