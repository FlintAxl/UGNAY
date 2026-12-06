import React from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import { ProtectedRoute } from './components/common/ProtectedRoute';
import { LoginPage } from './pages/LoginPage';
import { AdminLayout } from './layouts/AdminLayout';
import { DashboardPage } from './pages/admin/DashboardPage';
import { ApplicantsPage } from './pages/admin/ApplicantsPage';
import { PmesPage } from './pages/admin/PmesPage';
import { SeminarsPage } from './pages/admin/SeminarsPage';
import { AnnouncementsPage } from './pages/admin/AnnouncementsPage';
import { ContributionsPage } from './pages/admin/ContributionsPage';

export const App: React.FC = () => {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          {/* Public Login Route */}
          <Route path="/login" element={<LoginPage />} />

          {/* Protected Staff & Admin Routes */}
          <Route path="/admin" element={<ProtectedRoute />}>
            <Route element={<AdminLayout />}>
              <Route element={<ProtectedRoute allowedRoles={['admin']} />}>
                <Route index element={<DashboardPage />} />
                <Route path="applicants" element={<ApplicantsPage />} />
                <Route path="pmes" element={<PmesPage />} />
                <Route path="seminars" element={<SeminarsPage />} />
                <Route path="announcements" element={<AnnouncementsPage />} />
              </Route>
              <Route path="contributions" element={<ContributionsPage />} />
            </Route>
          </Route>

          {/* Root fallback */}
          <Route path="/" element={<Navigate to="/admin" replace />} />
          <Route path="*" element={<Navigate to="/admin" replace />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  );
};

export default App;
