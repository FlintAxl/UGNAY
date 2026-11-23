import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';
import { listApplicants, listPmes, listSeminars, listAdminAnnouncements } from '../../api/client';
import type { DashboardCounts } from '../../types';
import {
  Hourglass,
  Users,
  UserX,
  GraduationCap,
  Calendar,
  Megaphone,
  ArrowRight,
  RefreshCw,
} from 'lucide-react';

export const DashboardPage: React.FC = () => {
  const { user } = useAuth();
  const [counts, setCounts] = useState<DashboardCounts>({});
  const [loading, setLoading] = useState(true);

  const loadCounts = async () => {
    setLoading(true);
    try {
      const [pending, active, rejected, pmes, seminars, announcements] = await Promise.allSettled([
        listApplicants('PENDING'),
        listApplicants('ACTIVE'),
        listApplicants('REJECTED'),
        listPmes('SUBMITTED'),
        listSeminars(),
        listAdminAnnouncements('ACTIVE'),
      ]);

      setCounts({
        pending: pending.status === 'fulfilled' ? pending.value.length : null,
        active: active.status === 'fulfilled' ? active.value.length : null,
        rejected: rejected.status === 'fulfilled' ? rejected.value.length : null,
        pmes: pmes.status === 'fulfilled' ? pmes.value.length : null,
        seminars:
          seminars.status === 'fulfilled'
            ? seminars.value.filter((s) => s.status === 'SCHEDULED' && s.phase === 'UPCOMING').length
            : null,
        announcements: announcements.status === 'fulfilled' ? announcements.value.length : null,
      });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadCounts();
  }, []);

  const firstName = user?.full_name ? user.full_name.trim().split(/\s+/)[0] : 'Admin';
  const hour = new Date().getHours();
  const greeting = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';

  const totalReviews = [counts.pending, counts.pmes].filter((n): n is number => typeof n === 'number');
  const needReview = totalReviews.length > 0 ? totalReviews.reduce((sum, n) => sum + n, 0) : null;

  return (
    <div className="space-y-6">
      {/* Hero Welcome Card matching Flutter Admin Card gradient */}
      <div className="rounded-3xl bg-gradient-to-br from-[#0B2A6F] to-[#1D4ED8] p-8 text-white shadow-sm flex flex-col md:flex-row md:items-center md:justify-between gap-6">
        <div>
          <div className="flex items-center gap-2 text-white/70 text-xs font-semibold uppercase tracking-wider mb-2">
            <Calendar className="w-3.5 h-3.5" />
            {new Date().toLocaleDateString('en-US', {
              month: 'short',
              day: 'numeric',
              year: 'numeric',
            })}
          </div>
          <h1 className="text-3xl font-bold tracking-tight">Admin Dashboard</h1>
          <p className="text-white/80 text-sm mt-1">
            {greeting}, {firstName} &bull; Welcome back to your workspace
          </p>

          <div className="mt-4 inline-flex items-center gap-2 px-3 py-1.5 rounded-full bg-white/20 text-xs font-medium backdrop-blur-xs">
            <span className="w-2 h-2 rounded-full bg-white" />
            {loading ? (
              <span>Checking review queue...</span>
            ) : needReview === null ? (
              <span>Review queue unavailable</span>
            ) : needReview === 0 ? (
              <span>All caught up! No items need review.</span>
            ) : (
              <span>{needReview} item{needReview === 1 ? '' : 's'} need review</span>
            )}
          </div>
        </div>

        <button
          onClick={loadCounts}
          disabled={loading}
          className="self-start md:self-auto inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-white/10 hover:bg-white/20 text-xs font-medium text-white transition-colors"
        >
          <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin' : ''}`} />
          Refresh queues
        </button>
      </div>

      {/* Queues Section */}
      <div>
        <h2 className="text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-4">
          Review Queues & Overview
        </h2>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
          {/* Pending Applicants */}
          <Link
            to="/admin/applicants?status=PENDING"
            className="group block rounded-2xl border border-[#EEF0F3] bg-white p-5 hover:border-[#1D4ED8] hover:shadow-xs transition-all"
          >
            <div className="flex items-center justify-between mb-4">
              <div className="w-10 h-10 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8]">
                <Hourglass className="w-5 h-5" />
              </div>
              <span className="text-2xl font-bold text-[#111827] tabular-nums">
                {counts.pending ?? '—'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-[#111827]">Pending Applicants</h3>
                <p className="text-xs text-[#6B7280] mt-0.5">New registrations awaiting approval</p>
              </div>
              <ArrowRight className="w-4 h-4 text-[#9CA3AF] group-hover:text-[#1D4ED8] group-hover:translate-x-0.5 transition-all" />
            </div>
          </Link>

          {/* PMES Submissions */}
          <Link
            to="/admin/pmes?status=SUBMITTED"
            className="group block rounded-2xl border border-[#EEF0F3] bg-white p-5 hover:border-[#1D4ED8] hover:shadow-xs transition-all"
          >
            <div className="flex items-center justify-between mb-4">
              <div className="w-10 h-10 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8]">
                <GraduationCap className="w-5 h-5" />
              </div>
              <span className="text-2xl font-bold text-[#111827] tabular-nums">
                {counts.pmes ?? '—'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-[#111827]">PMES Applications</h3>
                <p className="text-xs text-[#6B7280] mt-0.5">Submitted seminar applications</p>
              </div>
              <ArrowRight className="w-4 h-4 text-[#9CA3AF] group-hover:text-[#1D4ED8] group-hover:translate-x-0.5 transition-all" />
            </div>
          </Link>

          {/* Upcoming Seminars */}
          <Link
            to="/admin/seminars"
            className="group block rounded-2xl border border-[#EEF0F3] bg-white p-5 hover:border-[#1D4ED8] hover:shadow-xs transition-all"
          >
            <div className="flex items-center justify-between mb-4">
              <div className="w-10 h-10 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8]">
                <Calendar className="w-5 h-5" />
              </div>
              <span className="text-2xl font-bold text-[#111827] tabular-nums">
                {counts.seminars ?? '—'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-[#111827]">Upcoming Seminars</h3>
                <p className="text-xs text-[#6B7280] mt-0.5">Scheduled PMES sessions</p>
              </div>
              <ArrowRight className="w-4 h-4 text-[#9CA3AF] group-hover:text-[#1D4ED8] group-hover:translate-x-0.5 transition-all" />
            </div>
          </Link>

          {/* Active Members */}
          <Link
            to="/admin/applicants?status=ACTIVE"
            className="group block rounded-2xl border border-[#EEF0F3] bg-white p-5 hover:border-[#1D4ED8] hover:shadow-xs transition-all"
          >
            <div className="flex items-center justify-between mb-4">
              <div className="w-10 h-10 rounded-xl bg-[#ECFDF3] flex items-center justify-center text-[#16A34A]">
                <Users className="w-5 h-5" />
              </div>
              <span className="text-2xl font-bold text-[#111827] tabular-nums">
                {counts.active ?? '—'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-[#111827]">Active Members</h3>
                <p className="text-xs text-[#6B7280] mt-0.5">Approved and assigned accounts</p>
              </div>
              <ArrowRight className="w-4 h-4 text-[#9CA3AF] group-hover:text-[#1D4ED8] group-hover:translate-x-0.5 transition-all" />
            </div>
          </Link>

          {/* Rejected Applicants */}
          <Link
            to="/admin/applicants?status=REJECTED"
            className="group block rounded-2xl border border-[#EEF0F3] bg-white p-5 hover:border-[#1D4ED8] hover:shadow-xs transition-all"
          >
            <div className="flex items-center justify-between mb-4">
              <div className="w-10 h-10 rounded-xl bg-[#FEF2F2] flex items-center justify-center text-[#EF4444]">
                <UserX className="w-5 h-5" />
              </div>
              <span className="text-2xl font-bold text-[#111827] tabular-nums">
                {counts.rejected ?? '—'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-[#111827]">Rejected Accounts</h3>
                <p className="text-xs text-[#6B7280] mt-0.5">Declined registration applications</p>
              </div>
              <ArrowRight className="w-4 h-4 text-[#9CA3AF] group-hover:text-[#1D4ED8] group-hover:translate-x-0.5 transition-all" />
            </div>
          </Link>

          {/* Active Announcements */}
          <Link
            to="/admin/announcements"
            className="group block rounded-2xl border border-[#EEF0F3] bg-white p-5 hover:border-[#1D4ED8] hover:shadow-xs transition-all"
          >
            <div className="flex items-center justify-between mb-4">
              <div className="w-10 h-10 rounded-xl bg-[#EEF2FF] flex items-center justify-center text-[#1D4ED8]">
                <Megaphone className="w-5 h-5" />
              </div>
              <span className="text-2xl font-bold text-[#111827] tabular-nums">
                {counts.announcements ?? '—'}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-[#111827]">Announcements</h3>
                <p className="text-xs text-[#6B7280] mt-0.5">Live updates on the landing screen</p>
              </div>
              <ArrowRight className="w-4 h-4 text-[#9CA3AF] group-hover:text-[#1D4ED8] group-hover:translate-x-0.5 transition-all" />
            </div>
          </Link>
        </div>
      </div>
    </div>
  );
};
