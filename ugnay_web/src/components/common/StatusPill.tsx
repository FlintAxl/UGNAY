import React from 'react';

export type StatusTone = 'info' | 'success' | 'danger' | 'neutral';

interface StatusPillProps {
  label: string;
  tone?: StatusTone;
  size?: 'sm' | 'md';
}

export const StatusPill: React.FC<StatusPillProps> = ({ label, tone = 'neutral', size = 'sm' }) => {
  const styles: Record<StatusTone, { bg: string; text: string; dot: string }> = {
    info: {
      bg: 'bg-[#EEF2FF]',
      text: 'text-[#1D4ED8]',
      dot: 'bg-[#1D4ED8]',
    },
    success: {
      bg: 'bg-[#ECFDF3]',
      text: 'text-[#16A34A]',
      dot: 'bg-[#16A34A]',
    },
    danger: {
      bg: 'bg-[#FEF2F2]',
      text: 'text-[#EF4444]',
      dot: 'bg-[#EF4444]',
    },
    neutral: {
      bg: 'bg-[#F3F4F6]',
      text: 'text-[#6B7280]',
      dot: 'bg-[#6B7280]',
    },
  };

  const current = styles[tone];
  const sizeClasses = size === 'sm' ? 'px-2.5 py-1 text-xs' : 'px-3 py-1.5 text-sm';

  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full font-medium ${sizeClasses} ${current.bg} ${current.text}`}
    >
      <span className={`h-1.5 w-1.5 rounded-full ${current.dot}`} />
      {label}
    </span>
  );
};
