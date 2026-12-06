import React from 'react';
import { Link, NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { Avatar } from '../components/common/Avatar';
import {
  ShieldCheck,
  LayoutDashboard,
  Users,
  GraduationCap,
  CalendarDays,
  Megaphone,
  Wallet,
  LogOut,
} from 'lucide-react';

export const AdminLayout: React.FC = () => {
  const { user, logout } = useAuth();
  const isAdmin = user?.role === 'admin';
  const homePath = isAdmin ? '/admin' : '/admin/contributions';

  const allNavItems = [
    { to: '/admin', label: 'Dashboard', icon: LayoutDashboard, end: true, adminOnly: true },
    { to: '/admin/applicants', label: 'Applicants & Members', icon: Users, end: false, adminOnly: true },
    { to: '/admin/pmes', label: 'PMES Applications', icon: GraduationCap, end: false, adminOnly: true },
    { to: '/admin/seminars', label: 'Seminars', icon: CalendarDays, end: false, adminOnly: true },
    { to: '/admin/announcements', label: 'Announcements', icon: Megaphone, end: false, adminOnly: true },
    { to: '/admin/contributions', label: 'Contributions', icon: Wallet, end: false, adminOnly: false },
  ];
  const navItems = allNavItems.filter((item) => !item.adminOnly || isAdmin);

  return (
    <div className="min-h-screen bg-[#F8FAFC] flex flex-col text-[#111827]">
      {/* Top Navigation Bar */}
      <header className="sticky top-0 z-40 bg-white border-b border-[#EEF0F3] shadow-xs">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex items-center justify-between h-16">
            {/* Logo & Brand */}
            <div className="flex items-center gap-8">
              <Link to={homePath} className="flex items-center gap-2.5">
                <div className="w-9 h-9 rounded-xl bg-[#1D4ED8] flex items-center justify-center text-white shadow-xs">
                  <ShieldCheck className="w-5 h-5" />
                </div>
                <div>
                  <span className="font-bold text-sm tracking-tight text-[#111827] block leading-tight">
                    PRIC MPC
                  </span>
                  <span className="text-[11px] text-[#6B7280] font-medium block">
                    {isAdmin ? 'Ugnay Admin' : 'Ugnay Finance'}
                  </span>
                </div>
              </Link>

              {/* Navigation Links */}
              <nav className="hidden md:flex items-center gap-1">
                {navItems.map((item) => {
                  const Icon = item.icon;
                  return (
                    <NavLink
                      key={item.to}
                      to={item.to}
                      end={item.end}
                      className={({ isActive }) =>
                        `inline-flex items-center gap-2 px-3.5 py-2 rounded-xl text-sm font-medium transition-colors ${
                          isActive
                            ? 'bg-[#EEF2FF] text-[#1D4ED8]'
                            : 'text-[#6B7280] hover:text-[#111827] hover:bg-[#F3F4F6]'
                        }`
                      }
                    >
                      <Icon className="w-4 h-4" />
                      {item.label}
                    </NavLink>
                  );
                })}
              </nav>
            </div>

            {/* Admin Profile & Logout */}
            <div className="flex items-center gap-3">
              <div className="hidden sm:flex items-center gap-3 pr-3 border-r border-[#EEF0F3]">
                <Avatar name={user?.full_name || 'Admin'} size="sm" />
                <div className="text-left">
                  <div className="text-xs font-semibold text-[#111827]">
                    {user?.full_name || 'Administrator'}
                  </div>
                  <div className="text-[10px] text-[#6B7280]">{user?.email}</div>
                </div>
              </div>

              <button
                onClick={logout}
                title="Log out"
                className="inline-flex items-center gap-1.5 p-2 sm:px-3 sm:py-1.5 rounded-xl text-xs font-medium text-[#6B7280] hover:text-[#EF4444] hover:bg-[#FEF2F2] transition-colors"
              >
                <LogOut className="w-4 h-4" />
                <span className="hidden sm:inline">Log out</span>
              </button>
            </div>
          </div>

          {/* Mobile Navigation bar */}
          <div className="md:hidden flex items-center gap-1 py-2 border-t border-[#EEF0F3] overflow-x-auto">
            {navItems.map((item) => {
              const Icon = item.icon;
              return (
                <NavLink
                  key={item.to}
                  to={item.to}
                  end={item.end}
                  className={({ isActive }) =>
                    `inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-medium whitespace-nowrap transition-colors ${
                      isActive
                        ? 'bg-[#EEF2FF] text-[#1D4ED8]'
                        : 'text-[#6B7280] hover:text-[#111827] hover:bg-[#F3F4F6]'
                    }`
                  }
                >
                  <Icon className="w-3.5 h-3.5" />
                  {item.label}
                </NavLink>
              );
            })}
          </div>
        </div>
      </header>

      {/* Main Body */}
      <main className="flex-1 max-w-7xl w-full mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <Outlet />
      </main>

      {/* Footer */}
      <footer className="bg-white border-t border-[#EEF0F3] py-4 text-center text-xs text-[#9CA3AF]">
        PRIC Multipurpose Cooperative &bull; Ugnay Core Administrative System
      </footer>
    </div>
  );
};
