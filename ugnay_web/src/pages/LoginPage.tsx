import React, { useState } from 'react';
import { useNavigate, Navigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { loginWithPassword, parseApiError } from '../api/client';
import { WebcamCapture } from '../components/auth/WebcamCapture';
import { Lock, Mail, ShieldCheck, AlertCircle, ArrowLeft } from 'lucide-react';

export const LoginPage: React.FC = () => {
  const navigate = useNavigate();
  const { user, isAuthenticated, loginWithFace } = useAuth();

  const [step, setStep] = useState<1 | 2>(1);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [faceToken, setFaceToken] = useState<string | null>(null);

  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (isAuthenticated) {
    const dest = user?.role === 'admin' ? '/admin' : '/admin/contributions';
    return <Navigate to={dest} replace />;
  }

  const handlePasswordSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setLoading(true);

    try {
      const res = await loginWithPassword(email.trim(), password);
      setFaceToken(res.face_token);
      setStep(2);
    } catch (err) {
      const parsed = parseApiError(err);
      setError(parsed.message);
    } finally {
      setLoading(false);
    }
  };

  const handleFaceCapture = async (blob: Blob) => {
    if (!faceToken) return;
    setError(null);
    setLoading(true);

    try {
      const me = await loginWithFace(faceToken, blob);
      navigate(me.role === 'admin' ? '/admin' : '/admin/contributions', {
        replace: true,
      });
    } catch (err: unknown) {
      if (err instanceof Error) {
        setError(err.message);
      } else {
        const parsed = parseApiError(err);
        setError(parsed.message || 'Face verification failed. Please try again.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#F8FAFC] flex flex-col justify-center items-center p-4">
      {/* Brand Header */}
      <div className="text-center mb-8">
        <div className="inline-flex items-center justify-center w-14 h-14 rounded-2xl bg-[#1D4ED8] text-white shadow-md mb-3">
          <ShieldCheck className="w-8 h-8" />
        </div>
        <h1 className="text-2xl font-bold tracking-tight text-[#111827]">PRIC Cooperative</h1>
        <p className="text-sm text-[#6B7280]">Ugnay Staff & Admin Portal</p>
      </div>

      {/* Card */}
      <div className="w-full max-w-md bg-white rounded-3xl p-8 shadow-sm border border-[#EEF0F3]">
        {error && (
          <div className="mb-6 flex items-start gap-3 rounded-xl bg-[#FEF2F2] p-4 text-[#EF4444] text-sm border border-red-100">
            <AlertCircle className="w-5 h-5 shrink-0 mt-0.5" />
            <div className="flex-1">{error}</div>
          </div>
        )}

        {step === 1 ? (
          <div>
            <div className="mb-6">
              <h2 className="text-xl font-semibold text-[#111827]">Sign in</h2>
              <p className="text-xs text-[#6B7280] mt-1">
                Enter your administrative credentials to begin 2-step verification.
              </p>
            </div>

            <form onSubmit={handlePasswordSubmit} className="space-y-4">
              <div>
                <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                  Email Address
                </label>
                <div className="relative">
                  <Mail className="absolute left-3.5 top-3 w-4 h-4 text-[#9CA3AF]" />
                  <input
                    type="email"
                    required
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="admin@coop.org"
                    className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] pl-10 pr-4 py-2.5 text-sm text-[#111827] placeholder-[#9CA3AF] focus:border-[#1D4ED8] focus:bg-white focus:outline-none transition-colors"
                  />
                </div>
              </div>

              <div>
                <label className="block text-xs font-semibold text-[#6B7280] uppercase tracking-wider mb-1.5">
                  Password
                </label>
                <div className="relative">
                  <Lock className="absolute left-3.5 top-3 w-4 h-4 text-[#9CA3AF]" />
                  <input
                    type="password"
                    required
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="••••••••"
                    className="w-full rounded-xl border border-[#EEF0F3] bg-[#F8FAFC] pl-10 pr-4 py-2.5 text-sm text-[#111827] placeholder-[#9CA3AF] focus:border-[#1D4ED8] focus:bg-white focus:outline-none transition-colors"
                  />
                </div>
              </div>

              <button
                type="submit"
                disabled={loading}
                className="w-full mt-2 inline-flex items-center justify-center py-3 px-4 bg-[#1D4ED8] hover:bg-[#1E40AF] disabled:bg-gray-300 text-white font-semibold rounded-xl shadow-sm transition-colors text-sm"
              >
                {loading ? 'Verifying credentials...' : 'Next: Face Verification'}
              </button>
            </form>
          </div>
        ) : (
          <div>
            <div className="flex items-center gap-2 mb-4">
              <button
                type="button"
                onClick={() => {
                  setStep(1);
                  setError(null);
                }}
                className="p-1 rounded-full text-[#6B7280] hover:bg-[#F3F4F6] transition-colors"
              >
                <ArrowLeft className="w-4 h-4" />
              </button>
              <div>
                <h2 className="text-lg font-semibold text-[#111827]">Face Verification</h2>
                <p className="text-xs text-[#6B7280]">Step 2 of 2: Live camera check</p>
              </div>
            </div>

            <WebcamCapture onCapture={handleFaceCapture} isProcessing={loading} />
          </div>
        )}
      </div>

      <p className="mt-8 text-xs text-[#9CA3AF]">
        &copy; {new Date().getFullYear()} Pantay Rural Improvement Club (PRIC) Cooperative.
      </p>
    </div>
  );
};
