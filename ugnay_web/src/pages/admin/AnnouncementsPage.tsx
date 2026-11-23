import React, { useEffect, useState } from 'react';
import {
  createAnnouncement,
  deleteAnnouncement,
  listAdminAnnouncements,
  parseApiError,
  updateAnnouncement,
} from '../../api/client';
import type { Announcement } from '../../types';
import { StatusPill } from '../../components/common/StatusPill';
import { Modal } from '../../components/common/Modal';
import { EmptyState } from '../../components/common/EmptyState';
import {
  AlertCircle,
  Calendar,
  CheckCircle2,
  Megaphone,
  Pencil,
  Plus,
  RefreshCw,
  Trash2,
} from 'lucide-react';

type FilterTab = 'ALL' | 'ACTIVE' | 'EXPIRED';

function formatDate(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return raw;
  const parsed = new Date(trimmed);
  if (Number.isNaN(parsed.getTime())) return raw;
  return parsed.toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
  });
}

function todayPhIso(): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Manila' }).format(new Date());
}

export const AnnouncementsPage: React.FC = () => {
  const [announcements, setAnnouncements] = useState<Announcement[]>([]);
  const [filter, setFilter] = useState<FilterTab>('ALL');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(null);

  // Create / Edit modal state
  const [formOpen, setFormOpen] = useState(false);
  const [editing, setEditing] = useState<Announcement | null>(null);
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [expiresAt, setExpiresAt] = useState('');
  const [formError, setFormError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  // Delete confirmation modal state
  const [deleteTarget, setDeleteTarget] = useState<Announcement | null>(null);
  const [deleting, setDeleting] = useState(false);

  const loadData = async () => {
    setLoading(true);
    setError(null);
    try {
      const data = await listAdminAnnouncements();
      setAnnouncements(data);
    } catch (err) {
      setError(parseApiError(err).message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const openCreate = () => {
    setEditing(null);
    setTitle('');
    setBody('');
    setExpiresAt('');
    setFormError(null);
    setFormOpen(true);
  };

  const openEdit = (item: Announcement) => {
    setEditing(item);
    setTitle(item.title);
    setBody(item.body);
    setExpiresAt(item.expires_at ?? '');
    setFormError(null);
    setFormOpen(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanTitle = title.trim();
    const cleanBody = body.trim();
    if (!cleanTitle || !cleanBody) {
      setFormError('Title and message are required.');
      return;
    }

    setSaving(true);
    setFormError(null);
    try {
      if (editing) {
        await updateAnnouncement(editing.id, {
          title: cleanTitle,
          body: cleanBody,
          expires_at: expiresAt.trim() || null,
        });
        setFeedback({ type: 'success', message: 'Announcement updated.' });
      } else {
        await createAnnouncement({
          title: cleanTitle,
          body: cleanBody,
          expires_at: expiresAt.trim() || null,
        });
        setFeedback({ type: 'success', message: 'Announcement published to the landing screen.' });
      }
      setFormOpen(false);
      await loadData();
    } catch (err) {
      setFormError(parseApiError(err).message);
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async () => {
    if (!deleteTarget) return;
    setDeleting(true);
    try {
      await deleteAnnouncement(deleteTarget.id);
      setFeedback({ type: 'success', message: 'Announcement deleted.' });
      setDeleteTarget(null);
      await loadData();
    } catch (err) {
      setFeedback({ type: 'error', message: parseApiError(err).message });
      setDeleteTarget(null);
    } finally {
      setDeleting(false);
    }
  };

  const activeCount = announcements.filter((a) => a.status === 'ACTIVE').length;
  const expiredCount = announcements.filter((a) => a.status === 'EXPIRED').length;
  const filtered = announcements.filter((a) => {
    if (filter === 'ACTIVE') return a.status === 'ACTIVE';
    if (filter === 'EXPIRED') return a.status === 'EXPIRED';
    return true;
  });

  const todayPh = todayPhIso();
  const minExpiryDate =
    editing && editing.expires_at && expiresAt === editing.expires_at ? undefined : todayPh;

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#111827]">Announcements</h1>
          <p className="text-sm text-[#6B7280]">
            Post cooperative updates that display immediately on the app landing screen.
          </p>
        </div>

        <div className="flex items-center gap-2 self-start">
          <button
            type="button"
            onClick={loadData}
            disabled={loading}
            className="inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-white border border-[#EEF0F3] hover:border-[#1D4ED8] text-xs font-semibold text-[#111827] shadow-2xs transition-colors"
          >
            <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin text-[#1D4ED8]' : ''}`} />
            Refresh
          </button>
          <button
            type="button"
            onClick={openCreate}
            className="inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-xs font-semibold text-white shadow-2xs transition-colors"
          >
            <Plus className="w-3.5 h-3.5" />
            New Announcement
          </button>
        </div>
      </div>

      {/* Feedback Banner */}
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

      {/* Filter Tabs */}
      <div className="flex items-center gap-2 flex-wrap">
        {(
          [
            { key: 'ALL', label: `All (${announcements.length})` },
            { key: 'ACTIVE', label: `Active (${activeCount})` },
            { key: 'EXPIRED', label: `Expired (${expiredCount})` },
          ] as const
        ).map((tab) => {
          const selected = filter === tab.key;
          return (
            <button
              key={tab.key}
              type="button"
              onClick={() => setFilter(tab.key)}
              className={`px-3.5 py-1.5 rounded-full text-xs font-semibold border transition-colors ${
                selected
                  ? 'bg-[#EEF2FF] text-[#1D4ED8] border-[#1D4ED8]/30'
                  : 'bg-white text-[#6B7280] border-[#EEF0F3] hover:text-[#111827]'
              }`}
            >
              {tab.label}
            </button>
          );
        })}
      </div>

      {/* Content */}
      {loading ? (
        <div className="space-y-3">
          <div className="h-32 rounded-2xl bg-white border border-[#EEF0F3] animate-pulse" />
          <div className="h-32 rounded-2xl bg-white border border-[#EEF0F3] animate-pulse" />
        </div>
      ) : error ? (
        <EmptyState
          title="Could not load announcements"
          subtitle={error}
          action={
            <button
              type="button"
              onClick={loadData}
              className="px-4 py-2 bg-[#1D4ED8] text-white text-xs font-semibold rounded-xl"
            >
              Retry
            </button>
          }
        />
      ) : filtered.length === 0 ? (
        <EmptyState
          title={
            filter === 'EXPIRED'
              ? 'No expired announcements'
              : filter === 'ACTIVE'
              ? 'No active announcements'
              : 'No announcements yet'
          }
          subtitle={
            filter === 'EXPIRED'
              ? 'Announcements past their expiration date will show up here.'
              : 'Create an announcement to publish updates to the app landing screen.'
          }
          action={
            filter === 'EXPIRED' ? undefined : (
              <button
                type="button"
                onClick={openCreate}
                className="inline-flex items-center gap-2 px-4 py-2 bg-[#1D4ED8] text-white text-xs font-semibold rounded-xl"
              >
                <Plus className="w-3.5 h-3.5" />
                New Announcement
              </button>
            )
          }
        />
      ) : (
        <div className="space-y-3">
          {filtered.map((item) => (
            <div
              key={item.id}
              className="rounded-2xl border border-[#EEF0F3] bg-white p-5 shadow-2xs"
            >
              <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4">
                <div className="flex items-start gap-3.5 min-w-0 flex-1">
                  <div className="w-10 h-10 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8] shrink-0 mt-0.5">
                    <Megaphone className="w-5 h-5" />
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-2.5 flex-wrap">
                      <h3 className="text-base font-semibold text-[#111827]">{item.title}</h3>
                      <StatusPill
                        label={item.status === 'EXPIRED' ? 'Expired' : 'Active'}
                        tone={item.status === 'EXPIRED' ? 'neutral' : 'success'}
                      />
                    </div>
                    <p className="text-sm text-[#374151] mt-2 whitespace-pre-line break-words">
                      {item.body}
                    </p>
                    <div className="flex items-center gap-3 flex-wrap text-xs text-[#6B7280] mt-3">
                      <span>Posted {formatDate(item.created_at)}</span>
                      {item.created_by_name && (
                        <>
                          <span>&bull;</span>
                          <span>By {item.created_by_name}</span>
                        </>
                      )}
                      {item.expires_at && (
                        <>
                          <span>&bull;</span>
                          <span className="inline-flex items-center gap-1 text-[#1D4ED8] font-medium">
                            <Calendar className="w-3.5 h-3.5" />
                            Expires {formatDate(item.expires_at)}
                          </span>
                        </>
                      )}
                    </div>
                  </div>
                </div>

                <div className="flex items-center gap-2 shrink-0">
                  <button
                    type="button"
                    onClick={() => openEdit(item)}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-[#EEF0F3] text-xs font-semibold text-[#111827] hover:bg-[#F3F4F6] transition-colors"
                  >
                    <Pencil className="w-3.5 h-3.5" />
                    Edit
                  </button>
                  <button
                    type="button"
                    onClick={() => setDeleteTarget(item)}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-red-200 text-xs font-semibold text-[#EF4444] hover:bg-[#FEF2F2] transition-colors"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                    Delete
                  </button>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Create / Edit Modal */}
      <Modal
        isOpen={formOpen}
        onClose={() => !saving && setFormOpen(false)}
        title={editing ? 'Edit Announcement' : 'New Announcement'}
      >
        <form onSubmit={handleSave} className="space-y-4">
          {formError && (
            <div className="flex items-center gap-2 p-3 rounded-xl bg-[#FEF2F2] border border-red-200 text-xs text-[#EF4444]">
              <AlertCircle className="w-4 h-4 shrink-0" />
              <span>{formError}</span>
            </div>
          )}

          <div>
            <label className="block text-xs font-semibold text-[#111827] mb-1.5">
              Title <span className="text-[#EF4444]">*</span>
            </label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              maxLength={150}
              required
              disabled={saving}
              placeholder="e.g. General Assembly Schedule"
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-sm text-[#111827] focus:border-[#1D4ED8] focus:bg-white focus:outline-none"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-[#111827] mb-1.5">
              Message <span className="text-[#EF4444]">*</span>
            </label>
            <textarea
              value={body}
              onChange={(e) => setBody(e.target.value)}
              maxLength={5000}
              rows={5}
              required
              disabled={saving}
              placeholder="Write the announcement details..."
              className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2.5 text-sm text-[#111827] focus:border-[#1D4ED8] focus:bg-white focus:outline-none resize-y"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-[#111827] mb-1.5">
              Expiration Date (optional)
            </label>
            <div className="flex items-center gap-2">
              <input
                type="date"
                value={expiresAt}
                min={minExpiryDate}
                onChange={(e) => setExpiresAt(e.target.value)}
                disabled={saving}
                className="flex-1 rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] px-3.5 py-2 text-sm text-[#111827] focus:border-[#1D4ED8] focus:bg-white focus:outline-none"
              />
              {expiresAt && (
                <button
                  type="button"
                  onClick={() => setExpiresAt('')}
                  disabled={saving}
                  className="px-3 py-2 rounded-xl border border-[#EEF0F3] text-xs font-semibold text-[#6B7280] hover:bg-[#F3F4F6] transition-colors"
                >
                  Clear
                </button>
              )}
            </div>
            <p className="text-[11px] text-[#6B7280] mt-1">
              Leave blank to keep visible until deleted. Auto-hides the day after this date.
            </p>
          </div>

          <div className="flex items-center justify-end gap-2 pt-2">
            <button
              type="button"
              onClick={() => setFormOpen(false)}
              disabled={saving}
              className="px-4 py-2 rounded-xl border border-[#EEF0F3] text-xs font-semibold text-[#6B7280] hover:bg-[#F3F4F6] transition-colors"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={saving}
              className="px-4 py-2 rounded-xl bg-[#1D4ED8] hover:bg-[#1E40AF] text-xs font-semibold text-white transition-colors disabled:opacity-60"
            >
              {saving ? 'Saving...' : editing ? 'Save Changes' : 'Publish Announcement'}
            </button>
          </div>
        </form>
      </Modal>

      {/* Delete Confirmation Modal */}
      <Modal
        isOpen={deleteTarget !== null}
        onClose={() => !deleting && setDeleteTarget(null)}
        title="Delete Announcement"
        maxWidth="sm"
      >
        <div className="space-y-4">
          <p className="text-sm text-[#374151]">
            Are you sure you want to delete{' '}
            <span className="font-semibold text-[#111827]">"{deleteTarget?.title}"</span>? It will
            no longer appear on the landing screen.
          </p>

          <div className="flex items-center justify-end gap-2">
            <button
              type="button"
              onClick={() => setDeleteTarget(null)}
              disabled={deleting}
              className="px-4 py-2 rounded-xl border border-[#EEF0F3] text-xs font-semibold text-[#6B7280] hover:bg-[#F3F4F6] transition-colors"
            >
              Cancel
            </button>
            <button
              type="button"
              onClick={handleDelete}
              disabled={deleting}
              className="px-4 py-2 rounded-xl bg-[#EF4444] hover:bg-red-600 text-xs font-semibold text-white transition-colors disabled:opacity-60"
            >
              {deleting ? 'Deleting...' : 'Delete'}
            </button>
          </div>
        </div>
      </Modal>
    </div>
  );
};
