import axios, { AxiosError, type InternalAxiosRequestConfig } from 'axios';
import type {
  Announcement,
  AnnouncementStatus,
  ApplicantDetail,
  ApplicantSummary,
  ContributionCreatePayload,
  ContributionRecord,
  ContributionStatus,
  EligibleMemberSummary,
  PmesApplicationDetail,
  PmesApplicationSummary,
  PmesPreferenceDate,
  PmesSeminarSummary,
  SeminarAttendance,
  User,
} from '../types';

export interface ApiErrorDetail {
  code: string;
  message: string;
  reason?: string;
}

export function parseApiError(error: unknown): ApiErrorDetail {
  if (axios.isAxiosError(error)) {
    const err = error as AxiosError<{ detail?: { code?: string; message?: string; reason?: string } }>;
    const detail = err.response?.data?.detail;
    if (detail && typeof detail === 'object') {
      return {
        code: detail.code || 'API_ERROR',
        message: detail.message || err.message,
        reason: detail.reason,
      };
    }
    if (typeof err.response?.data === 'string') {
      return { code: 'API_ERROR', message: err.response.data };
    }
    return { code: 'NETWORK_ERROR', message: err.message };
  }
  if (error instanceof Error) {
    return { code: 'UNKNOWN_ERROR', message: error.message };
  }
  return { code: 'UNKNOWN_ERROR', message: 'An unexpected error occurred.' };
}

const API_BASE_URL = `${(import.meta.env.VITE_API_URL || '').replace(/\/+$/, '')}/api/v1`;

const api = axios.create({
  baseURL: API_BASE_URL,
  headers: {
    'Content-Type': 'application/json',
  },
});

let isRefreshing = false;
let failedQueue: Array<{
  resolve: (value?: unknown) => void;
  reject: (reason?: unknown) => void;
}> = [];

const processQueue = (error: Error | null) => {
  failedQueue.forEach((prom) => {
    if (error) {
      prom.reject(error);
    } else {
      prom.resolve();
    }
  });
  failedQueue = [];
};

// Request interceptor to attach access_token
api.interceptors.request.use((config) => {
  const token = localStorage.getItem('access_token');
  if (token && config.headers) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

// Response interceptor to handle token refresh
api.interceptors.response.use(
  (response) => response,
  async (error: AxiosError) => {
    const originalRequest = error.config as (InternalAxiosRequestConfig & { _retry?: boolean }) | undefined;

    if (error.response?.status === 401 && originalRequest && !originalRequest._retry) {
      const refreshToken = localStorage.getItem('refresh_token');

      // If no refresh token or already on refresh route, log out
      if (!refreshToken || originalRequest.url?.includes('/auth/refresh')) {
        localStorage.removeItem('access_token');
        localStorage.removeItem('refresh_token');
        if (window.location.pathname !== '/login') {
          window.location.href = '/login';
        }
        return Promise.reject(error);
      }

      if (isRefreshing) {
        return new Promise((resolve, reject) => {
          failedQueue.push({ resolve, reject });
        })
          .then(() => api(originalRequest))
          .catch((err) => Promise.reject(err));
      }

      originalRequest._retry = true;
      isRefreshing = true;

      try {
        const res = await axios.post<{ access_token: string }>(`${API_BASE_URL}/auth/refresh`, {
          refresh_token: refreshToken,
        });
        const newAccessToken = res.data.access_token;
        localStorage.setItem('access_token', newAccessToken);
        originalRequest.headers.Authorization = `Bearer ${newAccessToken}`;
        processQueue(null);
        return api(originalRequest);
      } catch (refreshErr) {
        processQueue(refreshErr as Error);
        localStorage.removeItem('access_token');
        localStorage.removeItem('refresh_token');
        if (window.location.pathname !== '/login') {
          window.location.href = '/login';
        }
        return Promise.reject(refreshErr);
      } finally {
        isRefreshing = false;
      }
    }

    return Promise.reject(error);
  }
);

export default api;

// =========================================================================
// Auth API Endpoints
// =========================================================================

export async function loginWithPassword(email: string, password: string): Promise<{ face_token: string; message: string }> {
  const res = await api.post('/auth/login', { email, password });
  return res.data;
}

export async function verifyFace(faceToken: string, imageBlob: Blob): Promise<{ access_token: string; refresh_token: string; token_type: string }> {
  const formData = new FormData();
  formData.append('face_token', faceToken);
  formData.append('image', imageBlob, 'capture.jpg');

  const res = await api.post('/auth/verify-face', formData, {
    headers: { 'Content-Type': 'multipart/form-data' },
  });
  return res.data;
}

export async function getMe(): Promise<User> {
  const res = await api.get<User>('/auth/me');
  return res.data;
}

// =========================================================================
// Admin Applicants API Endpoints
// =========================================================================

export async function listApplicants(status = 'PENDING'): Promise<ApplicantSummary[]> {
  const res = await api.get<ApplicantSummary[]>('/admin/applicants', {
    params: { status },
  });
  return res.data;
}

export async function getApplicant(userId: string): Promise<ApplicantDetail> {
  const res = await api.get<ApplicantDetail>(`/admin/applicants/${userId}`);
  return res.data;
}

export async function approveApplicant(
  userId: string,
  role: string,
  membershipType: string
): Promise<{ message: string; role: string; membership_type: string }> {
  const res = await api.post(`/admin/applicants/${userId}/approve`, {
    role,
    membership_type: membershipType,
  });
  return res.data;
}

export async function rejectApplicant(userId: string, reason: string): Promise<{ message: string }> {
  const res = await api.post(`/admin/applicants/${userId}/reject`, { reason });
  return res.data;
}

export async function updateMembershipType(
  userId: string,
  membershipType: string
): Promise<{ message: string; membership_type: string }> {
  const res = await api.patch(`/admin/users/${userId}/membership-type`, {
    membership_type: membershipType,
  });
  return res.data;
}

// =========================================================================
// Admin PMES Applications API Endpoints
// =========================================================================

export async function listPmes(status = 'SUBMITTED'): Promise<PmesApplicationSummary[]> {
  const res = await api.get<PmesApplicationSummary[]>('/admin/pmes', {
    params: { status },
  });
  return res.data;
}

export async function getPmes(applicationId: string): Promise<PmesApplicationDetail> {
  const res = await api.get<PmesApplicationDetail>(`/admin/pmes/${applicationId}`);
  return res.data;
}

export async function approvePmes(applicationId: string): Promise<{ message: string; application: PmesApplicationDetail }> {
  const res = await api.post(`/admin/pmes/${applicationId}/approve`);
  return res.data;
}

export async function rejectPmes(applicationId: string, reason: string): Promise<{ message: string; application: PmesApplicationDetail }> {
  const res = await api.post(`/admin/pmes/${applicationId}/reject`, { reason });
  return res.data;
}

// =========================================================================
// Admin PMES Seminars API Endpoints
// =========================================================================

export async function listSeminars(): Promise<PmesSeminarSummary[]> {
  const res = await api.get<PmesSeminarSummary[]>('/admin/seminars');
  return res.data;
}

export async function listPreferences(): Promise<PmesPreferenceDate[]> {
  const res = await api.get<{ dates: PmesPreferenceDate[] }>('/admin/seminars/preferences');
  return res.data.dates;
}

export async function scheduleSeminar(date: string, venue?: string): Promise<PmesSeminarSummary> {
  const res = await api.post<PmesSeminarSummary>('/admin/seminars', {
    date,
    ...(venue ? { venue } : {}),
  });
  return res.data;
}

export async function cancelSeminar(id: string, reason?: string): Promise<PmesSeminarSummary> {
  const res = await api.post<PmesSeminarSummary>(`/admin/seminars/${id}/cancel`, {
    ...(reason ? { reason } : {}),
  });
  return res.data;
}

export async function getSeminarAttendance(id: string): Promise<SeminarAttendance> {
  const res = await api.get<SeminarAttendance>(`/admin/seminars/${id}/attendance`);
  return res.data;
}

// =========================================================================
// Admin Announcements API Endpoints
// =========================================================================

export async function listAdminAnnouncements(status?: AnnouncementStatus): Promise<Announcement[]> {
  const res = await api.get<Announcement[]>('/admin/announcements', {
    params: status ? { status } : undefined,
  });
  return res.data;
}

export async function createAnnouncement(payload: {
  title: string;
  body: string;
  expires_at?: string | null;
}): Promise<Announcement> {
  const res = await api.post<Announcement>('/admin/announcements', {
    title: payload.title,
    body: payload.body,
    expires_at: payload.expires_at || null,
  });
  return res.data;
}

export async function updateAnnouncement(
  id: string,
  payload: {
    title: string;
    body: string;
    expires_at?: string | null;
  }
): Promise<Announcement> {
  const res = await api.put<Announcement>(`/admin/announcements/${id}`, {
    title: payload.title,
    body: payload.body,
    expires_at: payload.expires_at || null,
  });
  return res.data;
}

export async function deleteAnnouncement(id: string): Promise<{ message: string }> {
  const res = await api.delete<{ message: string }>(`/admin/announcements/${id}`);
  return res.data;
}

// =========================================================================
// Finance & Contributions API Endpoints
// =========================================================================

export async function listEligibleMembers(search?: string): Promise<EligibleMemberSummary[]> {
  const res = await api.get<EligibleMemberSummary[]>('/contributions/members', {
    params: search && search.trim() ? { search: search.trim() } : undefined,
  });
  return res.data;
}

export async function listContributions(params?: {
  member_id?: string;
  status?: ContributionStatus;
}): Promise<ContributionRecord[]> {
  const res = await api.get<ContributionRecord[]>('/contributions', {
    params,
  });
  return res.data;
}

export async function recordContribution(
  payload: ContributionCreatePayload
): Promise<ContributionRecord> {
  const res = await api.post<ContributionRecord>('/contributions', {
    member_id: payload.member_id,
    amount: payload.amount,
    ...(payload.paid_date ? { paid_date: payload.paid_date } : {}),
    ...(payload.notes && payload.notes.trim() ? { notes: payload.notes.trim() } : {}),
  });
  return res.data;
}

export async function voidContribution(
  id: string,
  reason: string
): Promise<ContributionRecord> {
  const res = await api.post<ContributionRecord>(`/contributions/${id}/void`, {
    reason: reason.trim(),
  });
  return res.data;
}
