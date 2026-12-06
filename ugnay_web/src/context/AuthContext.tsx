import React, { createContext, useContext, useEffect, useState } from 'react';
import { getMe, verifyFace } from '../api/client';
import type { Role, User } from '../types';

export const PORTAL_ROLES: Role[] = ['admin', 'microfinance', 'savings'];

interface AuthContextType {
  user: User | null;
  isAuthenticated: boolean;
  isLoading: boolean;
  loginWithFace: (faceToken: string, imageBlob: Blob) => Promise<User>;
  logout: () => void;
  refreshUser: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<User | null>(null);
  const [isLoading, setIsLoading] = useState<boolean>(true);

  const checkAuth = async () => {
    const token = localStorage.getItem('access_token');
    if (!token) {
      setUser(null);
      setIsLoading(false);
      return;
    }

    try {
      const me = await getMe();
      if (!PORTAL_ROLES.includes(me.role)) {
        throw new Error('Access denied: Staff & Admins only.');
      }
      setUser(me);
    } catch {
      localStorage.removeItem('access_token');
      localStorage.removeItem('refresh_token');
      setUser(null);
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    checkAuth();
  }, []);

  const loginWithFace = async (faceToken: string, imageBlob: Blob): Promise<User> => {
    const tokens = await verifyFace(faceToken, imageBlob);
    localStorage.setItem('access_token', tokens.access_token);
    localStorage.setItem('refresh_token', tokens.refresh_token);

    const me = await getMe();
    if (!PORTAL_ROLES.includes(me.role)) {
      logout();
      throw new Error('Access denied: This portal is reserved for cooperative administrators and finance staff.');
    }
    setUser(me);
    return me;
  };

  const logout = () => {
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    setUser(null);
    window.location.href = '/login';
  };

  const refreshUser = async () => {
    try {
      const me = await getMe();
      setUser(me);
    } catch {
      // Ignore background refresh errors
    }
  };

  return (
    <AuthContext.Provider
      value={{
        user,
        isAuthenticated: !!user && PORTAL_ROLES.includes(user.role),
        isLoading,
        loginWithFace,
        logout,
        refreshUser,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = (): AuthContextType => {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
};
