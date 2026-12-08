import React, { useEffect, useMemo, useState } from 'react';
import {
  listSeminars,
  listPreferences,
  scheduleSeminar,
  cancelSeminar,
  getSeminarAttendance,
  parseApiError,
} from '../../api/client';
import type {
  PmesPreferenceDate,
  PmesSeminarSummary,
  SeminarAttendance,
} from '../../types';
import { StatusPill } from '../../components/common/StatusPill';
import { Avatar } from '../../components/common/Avatar';
import { Modal } from '../../components/common/Modal';
import { EmptyState } from '../../components/common/EmptyState';
import { Hairline } from '../../components/common/Hairline';
import {
  Calendar,
  CalendarDays,
  CalendarPlus,
  CheckCircle2,
  XCircle,
  RefreshCw,
  Users,
  Star,
  AlertCircle,
  ChevronRight,
  Eye,
} from 'lucide-react';

const MANILA_DATE_FORMAT = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'Asia/Manila',
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
});

const SATURDAY_LABEL_FORMAT = new Intl.DateTimeFormat('en-US', {
  timeZone: 'UTC',
  weekday: 'long',
  month: 'long',
  day: 'numeric',
  year: 'numeric',
});

function formatIsoUtcLabel(isoDate: string): string {
  const [y, m, d] = isoDate.split('-').map(Number);
  if (!y || !m || !d) return isoDate;
  return SATURDAY_LABEL_FORMAT.format(new Date(Date.UTC(y, m - 1, d)));
}

function getUpcomingSaturdays(count = 26): { value: string; label: string }[] {
  const todayIso = MANILA_DATE_FORMAT.format(new Date());
  const [y, m, d] = todayIso.split('-').map(Number);
  const base = new Date(Date.UTC(y, m - 1, d));
  const daysAhead = (6 - base.getUTCDay() + 7) % 7;

  const out: { value: string; label: string }[] = [];
  for (let i = 0; i < count; i++) {
    const dt = new Date(base.getTime());
    dt.setUTCDate(base.getUTCDate() + daysAhead + i * 7);
    const value = dt.toISOString().slice(0, 10);
    out.push({ value, label: SATURDAY_LABEL_FORMAT.format(dt) });
  }
  return out;
}

export const SeminarsPage: React.FC = () => {
  const [seminars, setSeminars] = useState<PmesSeminarSummary[]>([]);
  const [preferences, setPreferences] = useState<PmesPreferenceDate[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Scheduling Modal
  const [scheduleModalOpen, setScheduleModalOpen] = useState(false);
  const [targetDate, setTargetDate] = useState<string>('');
  const [targetVenue, setTargetVenue] = useState<string>('PRIC Cooperative');
  const [actionLoading, setActionLoading] = useState(false);

  // Cancel Modal
  const [cancelModalOpen, setCancelModalOpen] = useState(false);
  const [cancelSeminarId, setCancelSeminarId] = useState<string | null>(null);
  const [cancelReason, setCancelReason] = useState<string>('');

  // Attendance Modal
  const [attendanceModalOpen, setAttendanceModalOpen] = useState(false);
  const [attendanceData, setAttendanceData] = useState<SeminarAttendance | null>(null);
  const [attendanceLoading, setAttendanceLoading] = useState(false);

  // View Applicants for date Modal
  const [prefModalOpen, setPrefModalOpen] = useState(false);
  const [selectedPref, setSelectedPref] = useState<PmesPreferenceDate | null>(null);

  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  const loadData = async () => {
    setLoading(true);
    setError(null);
    try {
      const [sems, prefs] = await Promise.all([listSeminars(), listPreferences()]);
      setSeminars(sems);
      setPreferences(prefs);
    } catch (err) {
      setError(parseApiError(err).message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const upcomingSeminar = seminars.find((s) => s.status === 'SCHEDULED' && s.phase === 'UPCOMING');
  const bestPreference =
    preferences.find((p) => p.is_most_preferred && !p.is_past) ||
    preferences.find((p) => !p.is_past);

  const saturdayOptions = useMemo(() => {
    const prefByDate = new Map(preferences.map((p) => [p.date, p]));
    const baseList = getUpcomingSaturdays(26);
    const seen = new Set(baseList.map((o) => o.value));

    if (targetDate && !seen.has(targetDate)) {
      const pref = prefByDate.get(targetDate);
      baseList.push({
        value: targetDate,
        label: pref?.label || formatIsoUtcLabel(targetDate),
      });
      baseList.sort((a, b) => a.value.localeCompare(b.value));
    }

    return baseList.map((opt) => {
      const pref = prefByDate.get(opt.value);
      let hint = '';
      if (pref && pref.count > 0) {
        const countText = `${pref.count} applicant${pref.count === 1 ? '' : 's'}`;
        hint = pref.is_most_preferred && !pref.is_past
          ? ` (Most preferred • ${countText})`
          : ` (${countText})`;
      }
      return {
        value: opt.value,
        displayLabel: `${opt.label}${hint}`,
      };
    });
  }, [preferences, targetDate]);

  const handleOpenAttendance = async (seminarId: string) => {
    setAttendanceLoading(true);
    setAttendanceModalOpen(true);
    try {
      const data = await getSeminarAttendance(seminarId);
      setAttendanceData(data);
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
      setAttendanceModalOpen(false);
    } finally {
      setAttendanceLoading(false);
    }
  };

  const handleScheduleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!targetDate) return;
    setActionLoading(true);
    try {
      await scheduleSeminar(targetDate, targetVenue.trim());
      setFeedback({ type: 'success', message: `PMES seminar scheduled for ${targetDate}.` });
      setScheduleModalOpen(false);
      loadData();
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  const handleCancelSubmit = async () => {
    if (!cancelSeminarId) return;
    setActionLoading(true);
    try {
      await cancelSeminar(cancelSeminarId, cancelReason.trim());
      setFeedback({ type: 'success', message: 'PMES seminar was cancelled.' });
      setCancelModalOpen(false);
      loadData();
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
    } finally {
      setActionLoading(false);
    }
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#111827]">PMES Seminars</h1>
          <p className="text-sm text-[#6B7280]">
            Manage seminar scheduling, view applicant date preferences, and track member attendance.
          </p>
        </div>

        <button
          onClick={loadData}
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

      {loading ? (
        <div className="space-y-4">
          <div className="h-44 rounded-2xl bg-white border border-[#EEF0F3] animate-pulse" />
          <div className="h-64 rounded-2xl bg-white border border-[#EEF0F3] animate-pulse" />
        </div>
      ) : error ? (
        <EmptyState
          title="Could not load seminar data"
          subtitle={error}
          action={
            <button
              onClick={loadData}
              className="px-4 py-2 bg-[#1D4ED8] text-white text-xs font-semibold rounded-xl"
            >
              Retry
            </button>
          }
        />
      ) : (
        <div className="space-y-6">
          {/* Upcoming Seminar Spotlight Card */}
          {upcomingSeminar && (
            <div className="rounded-2xl border border-[#EEF0F3] bg-white p-6 shadow-2xs">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                <div className="flex items-start gap-4">
                  <div className="w-12 h-12 rounded-2xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8] shrink-0">
                    <CalendarDays className="w-6 h-6" />
                  </div>
                  <div>
                    <span className="text-xs font-semibold uppercase tracking-wider text-[#1D4ED8]">
                      Upcoming Seminar
                    </span>
                    <h3 className="text-xl font-bold text-[#111827] mt-0.5">{upcomingSeminar.label}</h3>
                    <p className="text-xs text-[#6B7280] mt-0.5">{upcomingSeminar.venue}</p>
                  </div>
                </div>

                <StatusPill label="Upcoming" tone="info" size="md" />
              </div>

              {/* Stat Tiles */}
              <div className="grid grid-cols-3 gap-3 my-5">
                <div className="p-3.5 rounded-xl bg-[#ECFDF3] text-center">
                  <span className="text-xl font-bold text-[#16A34A] block tabular-nums">
                    {upcomingSeminar.attending}
                  </span>
                  <span className="text-xs font-medium text-[#16A34A]">Attending</span>
                </div>
                <div className="p-3.5 rounded-xl bg-[#FEF2F2] text-center">
                  <span className="text-xl font-bold text-[#EF4444] block tabular-nums">
                    {upcomingSeminar.not_attending}
                  </span>
                  <span className="text-xs font-medium text-[#EF4444]">Can't attend</span>
                </div>
                <div className="p-3.5 rounded-xl bg-[#F3F4F6] text-center">
                  <span className="text-xl font-bold text-[#6B7280] block tabular-nums">
                    {upcomingSeminar.no_response}
                  </span>
                  <span className="text-xs font-medium text-[#6B7280]">No response</span>
                </div>
              </div>

              {/* Action Buttons */}
              <div className="flex flex-col sm:flex-row items-center gap-3">
                <button
                  type="button"
                  onClick={() => handleOpenAttendance(upcomingSeminar.id)}
                  className="w-full sm:flex-1 inline-flex items-center justify-center gap-2 px-4 py-2.5 bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold rounded-xl transition-colors shadow-2xs"
                >
                  <Users className="w-4 h-4" /> View Attendance List
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setCancelSeminarId(upcomingSeminar.id);
                    setCancelReason('');
                    setCancelModalOpen(true);
                  }}
                  className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-4 py-2.5 border border-red-200 text-red-600 hover:bg-red-50 text-xs font-semibold rounded-xl transition-colors"
                >
                  <XCircle className="w-4 h-4" /> Cancel Seminar
                </button>
              </div>
            </div>
          )}

          {/* Applicant Preferences Section */}
          <div className="rounded-2xl border border-[#EEF0F3] bg-white p-6 shadow-2xs">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-4">
              <div>
                <h3 className="text-base font-semibold text-[#111827]">Applicant Preferences</h3>
                <p className="text-xs text-[#6B7280]">
                  Saturdays preferred by submitted applicants awaiting their seminar.
                </p>
              </div>

              {bestPreference && !upcomingSeminar && (
                <button
                  type="button"
                  onClick={() => {
                    setTargetDate(bestPreference.date);
                    setScheduleModalOpen(true);
                  }}
                  className="inline-flex items-center gap-2 px-4 py-2 bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold rounded-xl transition-colors shadow-2xs"
                >
                  <Star className="w-3.5 h-3.5" /> Schedule Most Preferred ({bestPreference.date})
                </button>
              )}
            </div>

            {preferences.length === 0 ? (
              <p className="text-xs text-[#6B7280] py-4">No applicant date preferences recorded yet.</p>
            ) : (
              <div className="divide-y divide-[#EEF0F3] border border-[#EEF0F3] rounded-xl overflow-hidden">
                {preferences.map((pref) => (
                  <div
                    key={pref.date}
                    className="p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 hover:bg-[#F8FAFC] transition-colors"
                  >
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8] shrink-0">
                        <Calendar className="w-4 h-4" />
                      </div>
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="text-sm font-semibold text-[#111827]">{pref.label}</span>
                          {pref.is_most_preferred && !pref.is_past && (
                            <StatusPill label="Most Preferred" tone="info" />
                          )}
                          {pref.is_past && <StatusPill label="Past" tone="neutral" />}
                        </div>
                        <span className="text-xs text-[#6B7280]">
                          {pref.count} applicant{pref.count === 1 ? '' : 's'} chose this date
                        </span>
                      </div>
                    </div>

                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => {
                          setSelectedPref(pref);
                          setPrefModalOpen(true);
                        }}
                        className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-[#EEF0F3] text-xs font-semibold text-[#111827] hover:bg-gray-100 transition-colors"
                      >
                        <Eye className="w-3.5 h-3.5" /> View Applicants
                      </button>

                      {!pref.is_past && !upcomingSeminar && (
                        <button
                          type="button"
                          onClick={() => {
                            setTargetDate(pref.date);
                            setScheduleModalOpen(true);
                          }}
                          className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-lg bg-[#1D4ED8] hover:bg-[#1E40AF] text-white text-xs font-semibold transition-colors"
                        >
                          <CalendarPlus className="w-3.5 h-3.5" /> Schedule
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}

            {!upcomingSeminar && (
              <div className="mt-4 pt-4 border-t border-[#EEF0F3]">
                <button
                  type="button"
                  onClick={() => {
                    setTargetDate('');
                    setScheduleModalOpen(true);
                  }}
                  className="w-full py-2.5 border border-dashed border-[#1D4ED8] hover:bg-[#EEF2FF] text-[#1D4ED8] text-xs font-semibold rounded-xl transition-colors inline-flex items-center justify-center gap-2"
                >
                  <CalendarPlus className="w-4 h-4" /> Schedule Another Saturday
                </button>
              </div>
            )}
          </div>

          {/* Scheduled Seminars History */}
          <div className="rounded-2xl border border-[#EEF0F3] bg-white p-6 shadow-2xs">
            <h3 className="text-base font-semibold text-[#111827] mb-1">Scheduled Seminars</h3>
            <p className="text-xs text-[#6B7280] mb-4">Historical record of all created PMES sessions.</p>

            {seminars.length === 0 ? (
              <p className="text-xs text-[#6B7280] py-4">No seminars have been scheduled yet.</p>
            ) : (
              <div className="divide-y divide-[#EEF0F3] border border-[#EEF0F3] rounded-xl overflow-hidden">
                {seminars.map((sem) => (
                  <div
                    key={sem.id}
                    onClick={() => handleOpenAttendance(sem.id)}
                    className="p-4 flex items-center justify-between gap-4 hover:bg-[#F8FAFC] cursor-pointer transition-colors"
                  >
                    <div>
                      <div className="flex items-center gap-2">
                        <h4 className="text-sm font-semibold text-[#111827]">{sem.label}</h4>
                        <StatusPill
                          label={sem.phase}
                          tone={
                            sem.phase === 'UPCOMING'
                              ? 'info'
                              : sem.phase === 'PAST'
                              ? 'neutral'
                              : 'danger'
                          }
                        />
                      </div>
                      <p className="text-xs text-[#6B7280] mt-0.5">{sem.venue}</p>
                      <div className="flex items-center gap-3 text-xs text-[#6B7280] mt-1.5">
                        <span className="text-[#16A34A] font-medium">Attending: {sem.attending}</span>
                        <span>&bull;</span>
                        <span className="text-[#EF4444] font-medium">Can't attend: {sem.not_attending}</span>
                        <span>&bull;</span>
                        <span>No response: {sem.no_response}</span>
                      </div>
                    </div>

                    <ChevronRight className="w-5 h-5 text-[#9CA3AF]" />
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}

      {/* Schedule Seminar Modal */}
      <Modal
        isOpen={scheduleModalOpen}
        onClose={() => setScheduleModalOpen(false)}
        title="Schedule PMES Seminar"
      >
        <form onSubmit={handleScheduleSubmit} className="space-y-4">
          <p className="text-xs text-[#6B7280]">
            Scheduling a seminar invites all active associate members and assigns the seminar session.
          </p>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Select Saturday Date *
            </label>
            <select
              required
              value={targetDate}
              onChange={(e) => setTargetDate(e.target.value)}
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-xs text-[#111827] focus:border-[#1D4ED8] focus:outline-none"
            >
              <option value="" disabled>
                Select an upcoming Saturday...
              </option>
              {saturdayOptions.map((opt) => (
                <option key={opt.value} value={opt.value}>
                  {opt.displayLabel}
                </option>
              ))}
            </select>
            <p className="mt-1.5 text-[11px] text-[#6B7280]">
              Only upcoming Saturdays (Asia/Manila) are shown.
            </p>
          </div>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Venue
            </label>
            <input
              type="text"
              required
              value={targetVenue}
              onChange={(e) => setTargetVenue(e.target.value)}
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-xs text-[#111827] focus:border-[#1D4ED8] focus:outline-none"
            />
          </div>

          <div className="flex justify-end gap-3 pt-3 border-t border-[#EEF0F3]">
            <button
              type="button"
              onClick={() => setScheduleModalOpen(false)}
              className="px-4 py-2 rounded-xl text-xs font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={actionLoading || !targetDate}
              className="inline-flex items-center gap-1.5 px-5 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] disabled:opacity-50 text-white text-xs font-semibold shadow-xs"
            >
              {actionLoading ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <CalendarPlus className="w-3.5 h-3.5" />}
              Confirm Schedule
            </button>
          </div>
        </form>
      </Modal>

      {/* Cancel Seminar Modal */}
      <Modal
        isOpen={cancelModalOpen}
        onClose={() => setCancelModalOpen(false)}
        title="Cancel PMES Seminar"
      >
        <div className="space-y-4">
          <p className="text-xs text-[#6B7280]">
            Are you sure you want to cancel this scheduled seminar? Members will no longer see it as active.
          </p>

          <div>
            <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
              Cancellation Reason (Optional)
            </label>
            <textarea
              rows={3}
              value={cancelReason}
              onChange={(e) => setCancelReason(e.target.value)}
              placeholder="e.g. Venue maintenance, rescheduled..."
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] p-3 text-xs text-[#111827] focus:border-[#EF4444] focus:outline-none"
            />
          </div>

          <div className="flex justify-end gap-3 pt-3 border-t border-[#EEF0F3]">
            <button
              type="button"
              onClick={() => setCancelModalOpen(false)}
              className="px-4 py-2 rounded-xl text-xs font-medium text-[#6B7280] hover:bg-[#F3F4F6]"
            >
              Keep Seminar
            </button>
            <button
              type="button"
              onClick={handleCancelSubmit}
              disabled={actionLoading}
              className="inline-flex items-center gap-1.5 px-5 py-2 rounded-xl bg-[#EF4444] hover:bg-red-700 text-white text-xs font-semibold shadow-xs"
            >
              {actionLoading ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <XCircle className="w-3.5 h-3.5" />}
              Confirm Cancellation
            </button>
          </div>
        </div>
      </Modal>

      {/* View Preference Applicants Modal */}
      <Modal
        isOpen={prefModalOpen}
        onClose={() => setPrefModalOpen(false)}
        title={selectedPref ? `Applicants for ${selectedPref.label}` : 'Applicants'}
        maxWidth="lg"
      >
        {selectedPref && (
          <div className="space-y-4">
            <p className="text-xs text-[#6B7280]">
              {selectedPref.count} applicant{selectedPref.count === 1 ? '' : 's'} chose this date.
            </p>

            {selectedPref.applicants.length === 0 ? (
              <p className="text-xs text-[#9CA3AF] py-4 text-center">No applicants chose this date.</p>
            ) : (
              <div className="divide-y divide-[#EEF0F3] border border-[#EEF0F3] rounded-xl overflow-hidden max-h-80 overflow-y-auto">
                {selectedPref.applicants.map((a) => (
                  <div key={a.application_id} className="p-3 flex items-center gap-3">
                    <Avatar name={a.full_name} size="sm" />
                    <div>
                      <div className="text-xs font-semibold text-[#111827]">{a.full_name}</div>
                      <div className="text-[11px] text-[#6B7280]">
                        {a.email} &bull; {a.phone}
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}
      </Modal>

      {/* Attendance Detail Modal */}
      <Modal
        isOpen={attendanceModalOpen}
        onClose={() => setAttendanceModalOpen(false)}
        title={attendanceData ? `Attendance: ${attendanceData.seminar.label}` : 'Loading Attendance...'}
        maxWidth="2xl"
      >
        {attendanceLoading || !attendanceData ? (
          <div className="py-12 flex justify-center">
            <RefreshCw className="w-6 h-6 animate-spin text-[#1D4ED8]" />
          </div>
        ) : (
          <div className="space-y-6">
            {/* Header Totals */}
            <div className="grid grid-cols-4 gap-2 text-center">
              <div className="p-3 rounded-xl bg-gray-50 border border-[#EEF0F3]">
                <span className="text-lg font-bold text-[#111827] tabular-nums">
                  {attendanceData.totals.total}
                </span>
                <span className="text-[11px] text-[#6B7280] block">Invited</span>
              </div>
              <div className="p-3 rounded-xl bg-[#ECFDF3] border border-green-200">
                <span className="text-lg font-bold text-[#16A34A] tabular-nums">
                  {attendanceData.totals.attending}
                </span>
                <span className="text-[11px] text-[#16A34A] block">Attending</span>
              </div>
              <div className="p-3 rounded-xl bg-[#FEF2F2] border border-red-200">
                <span className="text-lg font-bold text-[#EF4444] tabular-nums">
                  {attendanceData.totals.not_attending}
                </span>
                <span className="text-[11px] text-[#EF4444] block">Declined</span>
              </div>
              <div className="p-3 rounded-xl bg-[#F3F4F6] border border-gray-200">
                <span className="text-lg font-bold text-[#6B7280] tabular-nums">
                  {attendanceData.totals.no_response}
                </span>
                <span className="text-[11px] text-[#6B7280] block">Pending</span>
              </div>
            </div>

            {/* Attending Group */}
            <div>
              <div className="flex items-center gap-2 mb-2">
                <span className="text-xs font-semibold text-[#16A34A] uppercase tracking-wider">
                  Attending ({attendanceData.attending.length})
                </span>
              </div>
              {attendanceData.attending.length === 0 ? (
                <p className="text-xs text-[#9CA3AF] p-3 rounded-xl bg-gray-50">No members attending yet.</p>
              ) : (
                <div className="divide-y divide-[#EEF0F3] border border-[#EEF0F3] rounded-xl overflow-hidden max-h-52 overflow-y-auto">
                  {attendanceData.attending.map((m) => (
                    <div key={m.user_id} className="p-3 flex items-center justify-between text-xs">
                      <div className="flex items-center gap-2.5">
                        <Avatar name={m.full_name} size="sm" />
                        <div>
                          <div className="font-semibold text-[#111827]">{m.full_name}</div>
                          <div className="text-[11px] text-[#6B7280]">
                            {m.email} &bull; {m.phone}
                          </div>
                        </div>
                      </div>
                      <StatusPill label="Attending" tone="success" />
                    </div>
                  ))}
                </div>
              )}
            </div>

            <Hairline />

            {/* Declined Group */}
            <div>
              <div className="flex items-center gap-2 mb-2">
                <span className="text-xs font-semibold text-[#EF4444] uppercase tracking-wider">
                  Cannot Attend ({attendanceData.not_attending.length})
                </span>
              </div>
              {attendanceData.not_attending.length === 0 ? (
                <p className="text-xs text-[#9CA3AF] p-3 rounded-xl bg-gray-50">No members have declined.</p>
              ) : (
                <div className="divide-y divide-[#EEF0F3] border border-[#EEF0F3] rounded-xl overflow-hidden max-h-52 overflow-y-auto">
                  {attendanceData.not_attending.map((m) => (
                    <div key={m.user_id} className="p-3 flex items-center justify-between text-xs">
                      <div className="flex items-center gap-2.5">
                        <Avatar name={m.full_name} size="sm" />
                        <div>
                          <div className="font-semibold text-[#111827]">{m.full_name}</div>
                          <div className="text-[11px] text-[#6B7280]">
                            {m.email} &bull; {m.phone}
                          </div>
                        </div>
                      </div>
                      <StatusPill label="Declined" tone="danger" />
                    </div>
                  ))}
                </div>
              )}
            </div>

            <Hairline />

            {/* No Response Group */}
            <div>
              <div className="flex items-center gap-2 mb-2">
                <span className="text-xs font-semibold text-[#6B7280] uppercase tracking-wider">
                  No Response ({attendanceData.no_response.length})
                </span>
              </div>
              {attendanceData.no_response.length === 0 ? (
                <p className="text-xs text-[#9CA3AF] p-3 rounded-xl bg-gray-50">All invited members have responded.</p>
              ) : (
                <div className="divide-y divide-[#EEF0F3] border border-[#EEF0F3] rounded-xl overflow-hidden max-h-52 overflow-y-auto">
                  {attendanceData.no_response.map((m) => (
                    <div key={m.user_id} className="p-3 flex items-center justify-between text-xs">
                      <div className="flex items-center gap-2.5">
                        <Avatar name={m.full_name} size="sm" />
                        <div>
                          <div className="font-semibold text-[#111827]">{m.full_name}</div>
                          <div className="text-[11px] text-[#6B7280]">
                            {m.email} &bull; {m.phone}
                          </div>
                        </div>
                      </div>
                      <StatusPill label="No response" tone="neutral" />
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}
      </Modal>
    </div>
  );
};
