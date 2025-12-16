import { useState } from 'react';
import { Select } from '~/components/ui/Input';
import { Input } from '~/components/ui/Input';
import { Button } from '~/components/ui/Button';
import type { TimeWindow, TimeRange } from '~/types';
import { getTimeRange } from '~/lib/utils';
import { Calendar, Clock } from 'lucide-react';

interface TimeWindowSelectorProps {
  value: TimeWindow;
  onChange: (timeRange: TimeRange) => void;
  customStart?: number;
  customEnd?: number;
  onCustomStartChange?: (value: number) => void;
  onCustomEndChange?: (value: number) => void;
}

export function TimeWindowSelector({ value, onChange, customStart, customEnd, onCustomStartChange, onCustomEndChange }: TimeWindowSelectorProps) {
  const [showCustom, setShowCustom] = useState(value === 'custom');

  const windows: { value: TimeWindow; label: string }[] = [
    { value: '1h', label: 'Last 1 hour' },
    { value: '24h', label: 'Last 24 hours' },
    { value: '7d', label: 'Last 7 days' },
    { value: '30d', label: 'Last 30 days' },
    { value: 'custom', label: 'Custom range' },
  ];

  const handleWindowChange = (newWindow: TimeWindow) => {
    if (newWindow === 'custom') {
      setShowCustom(true);
      const range = getTimeRange('custom', customStart, customEnd);
      onChange(range);
    } else {
      setShowCustom(false);
      onChange(getTimeRange(newWindow));
    }
  };

  const formatDateForInput = (timestamp?: number) => {
    if (!timestamp) return '';
    const date = new Date(timestamp * 1000);
    return date.toISOString().slice(0, 16);
  };

  const parseInputDate = (value: string) => {
    return Math.floor(new Date(value).getTime() / 1000);
  };

  return (
    <div className="flex flex-wrap items-end gap-4">
      <div className="flex items-center gap-2 bg-gray-100 dark:bg-gray-800 rounded-lg p-1">
        {windows.map((w) => (
          <button
            key={w.value}
            onClick={() => handleWindowChange(w.value)}
            className={`px-3 py-1.5 text-sm font-medium rounded-md transition-colors ${
              value === w.value
                ? 'bg-white dark:bg-gray-700 text-blue-600 dark:text-blue-400 shadow-sm'
                : 'text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white'
            }`}
          >
            {w.label}
          </button>
        ))}
      </div>

      {showCustom && (
        <div className="flex items-center gap-2">
          <div className="flex items-center gap-2">
            <Calendar className="w-4 h-4 text-gray-400" />
            <input
              type="datetime-local"
              value={formatDateForInput(customStart)}
              onChange={(e) => {
                const ts = parseInputDate(e.target.value);
                onCustomStartChange?.(ts);
                onChange(getTimeRange('custom', ts, customEnd));
              }}
              className="px-3 py-1.5 text-sm rounded-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-800 text-gray-900 dark:text-white"
            />
          </div>
          <span className="text-gray-400">to</span>
          <div className="flex items-center gap-2">
            <input
              type="datetime-local"
              value={formatDateForInput(customEnd)}
              onChange={(e) => {
                const ts = parseInputDate(e.target.value);
                onCustomEndChange?.(ts);
                onChange(getTimeRange('custom', customStart, ts));
              }}
              className="px-3 py-1.5 text-sm rounded-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-800 text-gray-900 dark:text-white"
            />
          </div>
        </div>
      )}
    </div>
  );
}

interface SensorFilterProps {
  sensors: { address: string; id: bigint }[];
  selectedSensor: string | null;
  onChange: (address: string | null) => void;
}

export function SensorFilter({ sensors, selectedSensor, onChange }: SensorFilterProps) {
  return (
    <div className="flex items-center gap-2">
      <select
        value={selectedSensor || ''}
        onChange={(e) => onChange(e.target.value || null)}
        className="px-3 py-2 text-sm rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-800 text-gray-900 dark:text-white"
      >
        <option value="">All Sensors</option>
        {sensors.map((s) => (
          <option key={s.address} value={s.address}>
            Sensor #{s.id.toString()} ({s.address.slice(0, 10)}...)
          </option>
        ))}
      </select>
    </div>
  );
}
