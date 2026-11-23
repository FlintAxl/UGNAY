import React from 'react';
import { Inbox } from 'lucide-react';

interface EmptyStateProps {
  title: string;
  subtitle?: string;
  action?: React.ReactNode;
  icon?: React.ReactNode;
}

export const EmptyState: React.FC<EmptyStateProps> = ({
  title,
  subtitle,
  action,
  icon,
}) => {
  return (
    <div className="flex flex-col items-center justify-center rounded-2xl border border-[#EEF0F3] bg-white p-12 text-center">
      <div className="mb-3 text-[#9CA3AF]">
        {icon || <Inbox className="h-10 w-10 stroke-[1.5]" />}
      </div>
      <h3 className="text-base font-semibold text-[#111827]">{title}</h3>
      {subtitle && <p className="mt-1 text-sm text-[#6B7280] max-w-sm">{subtitle}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
};
