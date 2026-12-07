import React, { useEffect, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import {
  listApplicants,
  getApplicant,
  approveApplicant,
  rejectApplicant,
  updateMembershipType,
  parseApiError,
} from '../../api/client';
import type { ApplicantDetail, ApplicantSummary, MembershipType, Role } from '../../types';
import { Avatar } from '../../components/common/Avatar';
import { StatusPill } from '../../components/common/StatusPill';
import { Modal } from '../../components/common/Modal';
import { EmptyState } from '../../components/common/EmptyState';
import { Hairline } from '../../components/common/Hairline';
import {
  CheckCircle2,
  XCircle,
  RefreshCw,
  Search,
  Check,
  X,
  AlertCircle,
  UserCheck,
} from 'lucide-react';

const STATUS_FILTERS = [
  { label: 'Pending Review', value: 'PENDING' },
  { label: 'Active Members', value: 'ACTIVE' },
  { label: 'Rejected', value: 'REJECTED' },
];

const ROLES: { value: Role; label: string }[] = [
  { value: 'member', label: 'Member (General)' },
  { value: 'logistics', label: 'Logistics Staff' },
  { value: 'production', label: 'Production Staff' },
  { value: 'marketing', label: 'Marketing Staff' },
  { value: 'microfinance', label: 'Microfinance Staff' },
  { value: 'savings', label: 'Savings Staff' },
];

export const ApplicantsPage: React.FC = () => {
  const [searchParams, setSearchParams] = useSearchParams();
  const currentStatus = searchParams.get('status') || 'PENDING';

  const [applicants, setApplicants] = useState<ApplicantSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState('');

  // Detail Modal State
  const [selectedApplicant, setSelectedApplicant] = useState<ApplicantDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [showRawOcr, setShowRawOcr] = useState(false);

  // Approval Modal State
  const [approveOpen, setApproveOpen] = useState(false);
  const [assignedRole, setAssignedRole] = useState<Role>('member');
  const [assignedMembership, setAssignedMembership] = useState<MembershipType>('ASSOCIATE');
  const [actionLoading, setActionLoading] = useState(false);

  // Reject Modal State
  const [rejectOpen, setRejectOpen] = useState(false);
  const [rejectReason, setRejectReason] = useState('');

  // Update Membership Modal State
  const [membershipOpen, setMembershipOpen] = useState(false);
  const [newMembership, setNewMembership] = useState<MembershipType>('FULLY_PLEDGED');

  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const loadData = async (status: string) => {
    setLoading(true);
    setError(null);
    try {
      const data = await listApplicants(status);
      setApplicants(data);
    } catch (err) {
      setError(parseApiError(err).message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData(currentStatus);
  }, [currentStatus]);

  const handleSelectApplicant = async (id: string) => {
    setDetailLoading(true);
    setShowRawOcr(false);
    setFeedback(null);
    try {
      const detail = await getApplicant(id);
      setSelectedApplicant(detail);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setDetailLoading(false);
    }
  };

  const handleApprove = async () => {
    if (!selectedApplicant) return;
    setActionLoading(true);
    try {
      await approveApplicant(selectedApplicant.id, assignedRole, assignedMembership);
      setFeedback({ type: 'success', message: `${selectedApplicant.full_name} has been approved.` });
      setApproveOpen(false);
      setSelectedApplicant(null);
      loadData(currentStatus);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  const handleReject = async () => {
    if (!selectedApplicant || !rejectReason.trim()) return;
    setActionLoading(true);
    try {
      await rejectApplicant(selectedApplicant.id, rejectReason.trim());
      setFeedback({ type: 'success', message: `${selectedApplicant.full_name}'s application was rejected.` });
      setRejectOpen(false);
      setSelectedApplicant(null);
      loadData(currentStatus);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  const handleUpdateMembership = async () => {
    if (!selectedApplicant) return;
    setActionLoading(true);
    try {
      await updateMembershipType(selectedApplicant.id, newMembership);
      setFeedback({
        type: 'success',
        message: `Membership updated to ${newMembership === 'FULLY_PLEDGED' ? 'Fully Pledged' : 'Associate'}.`,
      });
      setMembershipOpen(false);
      // Reload detail
      handleSelectApplicant(selectedApplicant.id);
      loadData(currentStatus);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  const filtered = applicants.filter(
    (a) =>
      a.full_name.toLowerCase().includes(search.toLowerCase()) ||
      a.email.toLowerCase().includes(search.toLowerCase()) ||
      a.phone.includes(search)
  );

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#111827]">Applicants & Members</h1>
          <p className="text-sm text-[#6B7280]">
            Review account registrations, assign roles, and manage cooperative member statuses.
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
        {/* Tab Pills */}
        <div className="flex items-center gap-1.5 p-1 bg-white rounded-2xl border border-[#EEF0F3]">
          {STATUS_FILTERS.map((f) => (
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

        {/* Search */}
        <div className="relative w-full md:w-72">
          <Search className="absolute left-3.5 top-2.5 w-4 h-4 text-[#9CA3AF]" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search by name or email..."
            className="w-full pl-10 pr-4 py-2 text-xs rounded-xl bg-white border border-[#EEF0F3] focus:border-[#1D4ED8] focus:outline-none"
          />
        </div>
      </div>

      {/* List */}
      {loading ? (
        <div className="space-y-3">
          {[1, 2, 3, 4, 5].map((i) => (
            <div key={i} className="h-18 rounded-2xl bg-white border border-[#EEF0F3] animate-pulse" />
          ))}
        </div>
      ) : error ? (
        <EmptyState
          title="Could not load applicants"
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
          title={`No ${currentStatus.toLowerCase()} applicants`}
          subtitle="There are currently no records matching this queue or search filter."
        />
      ) : (
        <div className="bg-white rounded-2xl border border-[#EEF0F3] divide-y divide-[#EEF0F3] overflow-hidden shadow-2xs">
          {filtered.map((a) => (
            <div
              key={a.id}
              onClick={() => handleSelectApplicant(a.id)}
              className="p-4 hover:bg-[#F8FAFC] cursor-pointer transition-colors flex items-center justify-between gap-4"
            >
              <div className="flex items-center gap-3.5">
                <Avatar name={a.full_name} size="md" />
                <div>
                  <h4 className="text-sm font-semibold text-[#111827]">{a.full_name}</h4>
                  <p className="text-xs text-[#6B7280] mt-0.5">
                    {a.email} &bull; {a.phone}
                  </p>
                </div>
              </div>

              <div className="flex items-center gap-3">
                {a.status === 'ACTIVE' ? (
                  <StatusPill
                    label={a.membership_type === 'FULLY_PLEDGED' ? 'Fully Pledged' : 'Associate'}
                    tone={a.membership_type === 'FULLY_PLEDGED' ? 'info' : 'neutral'}
                  />
                ) : (
                  <StatusPill
                    label={a.status}
                    tone={a.status === 'PENDING' ? 'info' : a.status === 'REJECTED' ? 'danger' : 'neutral'}
                  />
                )}
                <span className="text-[11px] text-[#9CA3AF] hidden sm:inline">
                  {new Date(a.created_at).toLocaleDateString()}
                </span>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Applicant Detail Modal */}
      <Modal
        isOpen={!!selectedApplicant || detailLoading}
        onClose={() => {
          setSelectedApplicant(null);
          setShowRawOcr(false);
        }}
        title={selectedApplicant ? selectedApplicant.full_name : 'Loading applicant...'}
        maxWidth="2xl"
      >
        {detailLoading || !selectedApplicant ? (
          <div className="py-12 flex justify-center">
            <RefreshCw className="w-6 h-6 animate-spin text-[#1D4ED8]" />
          </div>
        ) : (
          <div className="space-y-6">
            {/* Contact & Status Bar */}
            <div className="flex flex-wrap items-center justify-between gap-3 p-4 bg-[#F8FAFC] rounded-xl border border-[#EEF0F3]">
              <div>
                <span className="text-xs text-[#6B7280]">Account Status</span>
                <div className="mt-1 flex items-center gap-2">
                  <StatusPill
                    label={selectedApplicant.status}
                    tone={
                      selectedApplicant.status === 'ACTIVE'
                        ? 'success'
                        : selectedApplicant.status === 'PENDING'
                        ? 'info'
                        : 'danger'
                    }
                  />
                  {selectedApplicant.membership_type && (
                    <StatusPill
                      label={selectedApplicant.membership_type === 'FULLY_PLEDGED' ? 'Fully Pledged' : 'Associate'}
                      tone="neutral"
                    />
                  )}
                </div>
              </div>

              <div>
                <span className="text-xs text-[#6B7280]">Assigned Role</span>
                <div className="text-sm font-semibold capitalize text-[#111827]">
                  {selectedApplicant.role || 'Unassigned'}
                </div>
              </div>

              <div>
                <span className="text-xs text-[#6B7280]">Registered On</span>
                <div className="text-xs font-medium text-[#111827]">
                  {new Date(selectedApplicant.created_at).toLocaleDateString()}
                </div>
              </div>
            </div>

            {/* Info Grid */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
              <div>
                <span className="text-[#6B7280]">Email Address:</span>
                <div className="font-semibold text-sm text-[#111827] mt-0.5">{selectedApplicant.email}</div>
              </div>
              <div>
                <span className="text-[#6B7280]">Contact Number:</span>
                <div className="font-semibold text-sm text-[#111827] mt-0.5">{selectedApplicant.phone}</div>
              </div>
              <div className="sm:col-span-2">
                <span className="text-[#6B7280]">Residential Address:</span>
                <div className="font-medium text-sm text-[#111827] mt-0.5">{selectedApplicant.address}</div>
              </div>
              {selectedApplicant.rejection_reason && (
                <div className="sm:col-span-2 p-3 bg-red-50 border border-red-200 rounded-xl text-red-700">
                  <span className="font-semibold">Rejection Reason:</span>
                  <p className="mt-1">{selectedApplicant.rejection_reason}</p>
                </div>
              )}
            </div>

            <Hairline />

            {/* Photos Side-by-Side Comparison */}
            <div>
              <h4 className="text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-3">
                Submitted Verification Photos
              </h4>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                {/* ID Photo */}
                <div className="border border-[#EEF0F3] rounded-2xl p-3 bg-white">
                  <span className="text-xs font-semibold text-[#6B7280] block mb-2">Government ID</span>
                  <div className="h-52 rounded-xl bg-gray-100 flex items-center justify-center overflow-hidden">
                    {selectedApplicant.id_photo_url ? (
                      <img
                        src={selectedApplicant.id_photo_url}
                        alt="Submitted ID"
                        className="w-full h-full object-contain"
                      />
                    ) : (
                      <span className="text-xs text-[#9CA3AF]">No photo available</span>
                    )}
                  </div>
                </div>

                {/* Face Photo */}
                <div className="border border-[#EEF0F3] rounded-2xl p-3 bg-white">
                  <span className="text-xs font-semibold text-[#6B7280] block mb-2">Registration Selfie</span>
                  <div className="h-52 rounded-xl bg-gray-100 flex items-center justify-center overflow-hidden">
                    {selectedApplicant.face_photo_url ? (
                      <img
                        src={selectedApplicant.face_photo_url}
                        alt="Selfie"
                        className="w-full h-full object-contain"
                      />
                    ) : (
                      <span className="text-xs text-[#9CA3AF]">No photo available</span>
                    )}
                  </div>
                </div>
              </div>
            </div>

            {/* ID OCR Summary */}
            {selectedApplicant.id_ocr && (
              <div className="border border-[#EEF0F3] rounded-2xl p-4 bg-[#F8FAFC] space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <h4 className="text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
                    ID OCR Summary
                  </h4>
                  <StatusPill
                    label={
                      selectedApplicant.id_ocr.name_match_status === 'MATCH'
                        ? 'Name Matched'
                        : selectedApplicant.id_ocr.name_match_status === 'PARTIAL'
                        ? 'Partial Match'
                        : selectedApplicant.id_ocr.name_match_status === 'MISMATCH'
                        ? 'Name Mismatch'
                        : 'No Text Read'
                    }
                    tone={
                      selectedApplicant.id_ocr.name_match_status === 'MATCH'
                        ? 'success'
                        : selectedApplicant.id_ocr.name_match_status === 'PARTIAL'
                        ? 'info'
                        : selectedApplicant.id_ocr.name_match_status === 'MISMATCH'
                        ? 'danger'
                        : 'neutral'
                    }
                  />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 text-xs">
                  <div>
                    <span className="text-[#6B7280]">Detected ID</span>
                    <div className="font-semibold text-[#111827] mt-0.5">
                      {selectedApplicant.id_ocr.detected_id_type || 'Unrecognized ID'}
                    </div>
                  </div>
                  <div>
                    <span className="text-[#6B7280]">OCR Extracted Name</span>
                    <div className="font-semibold text-[#111827] mt-0.5">
                      {selectedApplicant.id_ocr.extracted_name || 'Not extracted'}
                    </div>
                  </div>
                  <div className="sm:col-span-2">
                    <span className="text-[#6B7280]">OCR Extracted Address</span>
                    <div className="font-medium text-[#111827] mt-0.5">
                      {selectedApplicant.id_ocr.extracted_address || 'Not extracted'}
                    </div>
                  </div>
                </div>

                {selectedApplicant.id_ocr.raw_text && (
                  <div>
                    <button
                      type="button"
                      onClick={() => setShowRawOcr((prev) => !prev)}
                      className="text-xs font-semibold text-[#1D4ED8] hover:underline"
                    >
                      {showRawOcr ? 'Hide raw OCR text' : 'Show raw OCR text'}
                    </button>
                    {showRawOcr && (
                      <pre className="mt-2 p-3 rounded-xl bg-white border border-[#EEF0F3] text-xs text-[#4B5563] whitespace-pre-wrap break-words max-h-48 overflow-y-auto">
                        {selectedApplicant.id_ocr.raw_text}
                      </pre>
                    )}
                  </div>
                )}
              </div>
            )}

            {/* Actions for Pending */}
            {selectedApplicant.status === 'PENDING' && (
              <div className="pt-4 flex items-center justify-end gap-3 border-t border-[#EEF0F3]">
                <button
                  type="button"
                  onClick={() => setRejectOpen(true)}
                  className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-xl border border-red-200 text-red-600 hover:bg-red-50 text-xs font-semibold transition-colors"
                >
                  <XCircle className="w-4 h-4" /> Reject Applicant
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setAssignedRole('member');
                    setAssignedMembership('ASSOCIATE');
                    setApproveOpen(true);
                  }}
                  className="inline-flex items-center gap-1.5 px-5 py-2.5 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold shadow-xs transition-colors"
                >
                  <CheckCircle2 className="w-4 h-4" /> Approve Applicant
                </button>
              </div>
            )}

            {/* Actions for Active */}
            {selectedApplicant.status === 'ACTIVE' && (
              <div className="pt-4 flex items-center justify-end gap-3 border-t border-[#EEF0F3]">
                <button
                  type="button"
                  onClick={() => {
                    setNewMembership(
                      selectedApplicant.membership_type === 'FULLY_PLEDGED' ? 'ASSOCIATE' : 'FULLY_PLEDGED'
                    );
                    setMembershipOpen(true);
                  }}
                  className="inline-flex items-center gap-1.5 px-4 py-2.5 rounded-xl border border-[#1D4ED8] text-[#1D4ED8] hover:bg-[#EEF2FF] text-xs font-semibold transition-colors"
                >
                  <UserCheck className="w-4 h-4" /> Change Membership Type
                </button>
              </div>
            )}
          </div>
        )}
      </Modal>

      {/* Approval Confirmation Dialog */}
      <Modal isOpen={approveOpen} onClose={() => setApproveOpen(false)} title="Approve Applicant Account">
        <div className="space-y-4">
          <p className="text-xs text-[#6B7280]">
            Confirm approval for <strong className="text-[#111827]">{selectedApplicant?.full_name}</strong>. Assign their
            system role and membership category.
          </p>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Assigned Role
            </label>
            <select
              value={assignedRole}
              onChange={(e) => setAssignedRole(e.target.value as Role)}
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-xs text-[#111827] focus:border-[#1D4ED8] focus:outline-none"
            >
              {ROLES.map((r) => (
                <option key={r.value} value={r.value}>
                  {r.label}
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Membership Category
            </label>
            <div className="grid grid-cols-2 gap-3">
              <label
                className={`p-3 rounded-xl border cursor-pointer text-xs flex flex-col gap-1 transition-all ${
                  assignedMembership === 'ASSOCIATE'
                    ? 'border-[#1D4ED8] bg-[#EEF2FF] text-[#1D4ED8]'
                    : 'border-[#EEF0F3] hover:border-gray-300 text-[#111827]'
                }`}
              >
                <input
                  type="radio"
                  name="membership"
                  checked={assignedMembership === 'ASSOCIATE'}
                  onChange={() => setAssignedMembership('ASSOCIATE')}
                  className="sr-only"
                />
                <span className="font-semibold">Associate Member</span>
                <span className="text-[11px] text-[#6B7280]">Standard membership tier</span>
              </label>

              <label
                className={`p-3 rounded-xl border cursor-pointer text-xs flex flex-col gap-1 transition-all ${
                  assignedMembership === 'FULLY_PLEDGED'
                    ? 'border-[#1D4ED8] bg-[#EEF2FF] text-[#1D4ED8]'
                    : 'border-[#EEF0F3] hover:border-gray-300 text-[#111827]'
                }`}
              >
                <input
                  type="radio"
                  name="membership"
                  checked={assignedMembership === 'FULLY_PLEDGED'}
                  onChange={() => setAssignedMembership('FULLY_PLEDGED')}
                  className="sr-only"
                />
                <span className="font-semibold">Fully Pledged</span>
                <span className="text-[11px] text-[#6B7280]">Full rights & voting share</span>
              </label>
            </div>
          </div>

          <div className="flex justify-end gap-3 pt-3 border-t border-[#EEF0F3]">
            <button
              onClick={() => setApproveOpen(false)}
              className="px-4 py-2 rounded-xl text-xs font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
            >
              Cancel
            </button>
            <button
              onClick={handleApprove}
              disabled={actionLoading}
              className="inline-flex items-center gap-1.5 px-5 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold shadow-xs"
            >
              {actionLoading ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <Check className="w-3.5 h-3.5" />}
              Confirm Approval
            </button>
          </div>
        </div>
      </Modal>

      {/* Reject Confirmation Dialog */}
      <Modal isOpen={rejectOpen} onClose={() => setRejectOpen(false)} title="Decline Applicant Registration">
        <div className="space-y-4">
          <p className="text-xs text-[#6B7280]">
            Please enter the reason for rejecting <strong className="text-[#111827]">{selectedApplicant?.full_name}</strong>.
            This will be recorded in the audit log and visible to the applicant.
          </p>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Reason for Rejection *
            </label>
            <textarea
              required
              rows={3}
              value={rejectReason}
              onChange={(e) => setRejectReason(e.target.value)}
              placeholder="e.g. Unclear government ID, invalid address details..."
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
              Confirm Rejection
            </button>
          </div>
        </div>
      </Modal>

      {/* Membership Type Update Dialog */}
      <Modal
        isOpen={membershipOpen}
        onClose={() => setMembershipOpen(false)}
        title="Update Member Membership Type"
      >
        <div className="space-y-4">
          <p className="text-xs text-[#6B7280]">
            Change membership category for <strong className="text-[#111827]">{selectedApplicant?.full_name}</strong>.
          </p>

          <div className="grid grid-cols-2 gap-3">
            <label
              className={`p-3 rounded-xl border cursor-pointer text-xs flex flex-col gap-1 transition-all ${
                newMembership === 'ASSOCIATE'
                  ? 'border-[#1D4ED8] bg-[#EEF2FF] text-[#1D4ED8]'
                  : 'border-[#EEF0F3] hover:border-gray-300 text-[#111827]'
              }`}
            >
              <input
                type="radio"
                name="newMembership"
                checked={newMembership === 'ASSOCIATE'}
                onChange={() => setNewMembership('ASSOCIATE')}
                className="sr-only"
              />
              <span className="font-semibold">Associate Member</span>
              <span className="text-[11px] text-[#6B7280]">Standard membership tier</span>
            </label>

            <label
              className={`p-3 rounded-xl border cursor-pointer text-xs flex flex-col gap-1 transition-all ${
                newMembership === 'FULLY_PLEDGED'
                  ? 'border-[#1D4ED8] bg-[#EEF2FF] text-[#1D4ED8]'
                  : 'border-[#EEF0F3] hover:border-gray-300 text-[#111827]'
              }`}
            >
              <input
                type="radio"
                name="newMembership"
                checked={newMembership === 'FULLY_PLEDGED'}
                onChange={() => setNewMembership('FULLY_PLEDGED')}
                className="sr-only"
              />
              <span className="font-semibold">Fully Pledged</span>
              <span className="text-[11px] text-[#6B7280]">Full cooperative rights</span>
            </label>
          </div>

          <div className="flex justify-end gap-3 pt-3 border-t border-[#EEF0F3]">
            <button
              onClick={() => setMembershipOpen(false)}
              className="px-4 py-2 rounded-xl text-xs font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
            >
              Cancel
            </button>
            <button
              onClick={handleUpdateMembership}
              disabled={actionLoading}
              className="inline-flex items-center gap-1.5 px-5 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold shadow-xs"
            >
              {actionLoading ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <Check className="w-3.5 h-3.5" />}
              Save Change
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
};
