import React from 'react';

export const Hairline: React.FC<{ className?: string }> = ({ className = '' }) => (
  <hr className={`border-0 border-t border-[#EEF0F3] my-3 ${className}`} />
);
