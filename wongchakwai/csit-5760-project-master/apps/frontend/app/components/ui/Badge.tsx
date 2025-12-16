import { cn } from '~/lib/utils';

interface BadgeProps {
  children: React.ReactNode;
  variant?: 'default' | 'success' | 'warning' | 'danger' | 'info';
  size?: 'sm' | 'md';
  className?: string;
}

export function Badge({ children, variant = 'default', size = 'md', className }: BadgeProps) {
  const variants = {
    default: 'bg-gray-100 text-gray-800 dark:bg-gray-800 dark:text-gray-200',
    success: 'bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-400',
    warning: 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900/30 dark:text-yellow-400',
    danger: 'bg-red-100 text-red-800 dark:bg-red-900/30 dark:text-red-400',
    info: 'bg-blue-100 text-blue-800 dark:bg-blue-900/30 dark:text-blue-400',
  };

  const sizes = {
    sm: 'px-2 py-0.5 text-xs',
    md: 'px-2.5 py-1 text-sm',
  };

  return <span className={cn('inline-flex items-center font-medium rounded-full', variants[variant], sizes[size], className)}>{children}</span>;
}

interface StalenessIndicatorProps {
  stalenessSeconds: number;
  thresholdMinutes?: number;
  showLabel?: boolean;
}

export function StalenessIndicator({ stalenessSeconds, thresholdMinutes = 60, showLabel = false }: StalenessIndicatorProps) {
  const thresholdSeconds = thresholdMinutes * 60;

  let variant: 'success' | 'warning' | 'danger';
  let label: string;

  if (stalenessSeconds < thresholdSeconds * 0.5) {
    variant = 'success';
    label = 'Fresh';
  } else if (stalenessSeconds < thresholdSeconds) {
    variant = 'warning';
    label = 'Aging';
  } else {
    variant = 'danger';
    label = 'Stale';
  }

  if (!showLabel) {
    return (
      <span
        className={cn('inline-block w-2.5 h-2.5 rounded-full', {
          'bg-green-500': variant === 'success',
          'bg-yellow-500': variant === 'warning',
          'bg-red-500': variant === 'danger',
        })}
      />
    );
  }

  return <Badge variant={variant}>{label}</Badge>;
}

interface ProgressBarProps {
  value: number;
  max?: number;
  size?: 'sm' | 'md' | 'lg';
  variant?: 'default' | 'success' | 'warning' | 'danger';
  showLabel?: boolean;
  className?: string;
}

export function ProgressBar({ value, max = 100, size = 'md', variant = 'default', showLabel = false, className }: ProgressBarProps) {
  const percentage = Math.min(100, Math.max(0, (value / max) * 100));

  const sizes = {
    sm: 'h-1.5',
    md: 'h-2.5',
    lg: 'h-4',
  };

  const variants = {
    default: 'bg-blue-600',
    success: 'bg-green-600',
    warning: 'bg-yellow-600',
    danger: 'bg-red-600',
  };

  return (
    <div className={cn('w-full', className)}>
      <div className={cn('w-full bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden', sizes[size])}>
        <div className={cn('h-full rounded-full transition-all duration-300', variants[variant])} style={{ width: `${percentage}%` }} />
      </div>
      {showLabel && <p className="text-sm text-gray-600 dark:text-gray-400 mt-1">{percentage.toFixed(1)}%</p>}
    </div>
  );
}
