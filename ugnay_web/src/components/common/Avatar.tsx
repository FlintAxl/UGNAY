import React from 'react';

interface AvatarProps {
  name: string;
  size?: 'sm' | 'md' | 'lg';
}

export const Avatar: React.FC<AvatarProps> = ({ name, size = 'md' }) => {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  const initials = parts.length === 0
    ? '?'
    : (parts[0][0] + (parts.length > 1 ? parts[parts.length - 1][0] : '')).toUpperCase();

  const sizeClasses = {
    sm: 'w-8 h-8 text-xs',
    md: 'w-10 h-10 text-sm',
    lg: 'w-12 h-12 text-base',
  }[size];

  return (
    <div
      className={`inline-flex items-center justify-center rounded-full bg-[#EEF2FF] font-bold text-[#1D4ED8] ${sizeClasses}`}
    >
      {initials}
    </div>
  );
};
