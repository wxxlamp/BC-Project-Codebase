import { useState, useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Badge, StalenessIndicator } from '~/components/ui/Badge';
import { useStaleness } from '~/hooks/useAnalytics';
import { formatAddress, formatTimestamp, getRelativeTime } from '~/lib/utils';
import { PieChart, Pie, Cell, ResponsiveContainer, BarChart, Bar, XAxis, YAxis, Tooltip, CartesianGrid } from 'recharts';
import { Clock, AlertTriangle, CheckCircle, Timer } from 'lucide-react';
import { Input } from '~/components/ui/Input';

export function StalenessView() {
  const [thresholdMinutes, setThresholdMinutes] = useState(60);
  const [filterStale, setFilterStale] = useState(false);

  const { stalenessInfo, staleSensors, freshSensors, distribution, staleCount, freshCount } = useStaleness(thresholdMinutes);

  const pieData = [
    { name: 'Fresh', value: freshCount, color: '#10B981' },
    { name: 'Stale', value: staleCount, color: '#EF4444' },
  ];

  const displayData = filterStale ? staleSensors : stalenessInfo;

  const columns = [
    {
      header: 'Status',
      accessor: (row: (typeof stalenessInfo)[0]) => <StalenessIndicator stalenessSeconds={row.stalenessSeconds} thresholdMinutes={thresholdMinutes} showLabel />,
      className: 'w-24',
    },
    {
      header: 'Sensor',
      accessor: (row: (typeof stalenessInfo)[0]) => (
        <div>
          <span className="font-medium text-gray-900 dark:text-white">Sensor #{row.sensorId.toString()}</span>
          <p className="text-xs text-gray-500 font-mono">{formatAddress(row.sensorAddress)}</p>
        </div>
      ),
    },
    {
      header: 'Last Reading',
      accessor: (row: (typeof stalenessInfo)[0]) =>
        row.lastReadingTimestamp > 0 ? formatTimestamp(row.lastReadingTimestamp) : <span className="text-gray-400">Never</span>,
    },
    {
      header: 'Time Ago',
      accessor: (row: (typeof stalenessInfo)[0]) => (row.lastReadingTimestamp > 0 ? getRelativeTime(row.lastReadingTimestamp) : <span className="text-gray-400">—</span>),
    },
    {
      header: 'Staleness',
      accessor: (row: (typeof stalenessInfo)[0]) => {
        if (row.stalenessSeconds === Infinity) return '∞';
        const hours = Math.floor(row.stalenessSeconds / 3600);
        const minutes = Math.floor((row.stalenessSeconds % 3600) / 60);
        if (hours > 0) return `${hours}h ${minutes}m`;
        return `${minutes}m`;
      },
    },
  ];

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Staleness Analysis</h2>
          <p className="text-gray-500 dark:text-gray-400 mt-1">Monitor sensor freshness and identify stale devices</p>
        </div>
        <div className="flex items-center gap-4">
          <div className="flex items-center gap-2">
            <label className="text-sm text-gray-600 dark:text-gray-400">Threshold:</label>
            <input
              type="number"
              value={thresholdMinutes}
              onChange={(e) => setThresholdMinutes(parseInt(e.target.value) || 60)}
              className="w-20 px-3 py-1.5 text-sm rounded-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-800 text-gray-900 dark:text-white"
              min={1}
            />
            <span className="text-sm text-gray-600 dark:text-gray-400">minutes</span>
          </div>
          <label className="flex items-center gap-2 cursor-pointer">
            <input
              type="checkbox"
              checked={filterStale}
              onChange={(e) => setFilterStale(e.target.checked)}
              className="w-4 h-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
            />
            <span className="text-sm text-gray-600 dark:text-gray-400">Show stale only</span>
          </label>
        </div>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Fresh Sensors" value={freshCount} subtitle={`< ${thresholdMinutes} min old`} icon={<CheckCircle className="w-5 h-5" />} />
        <StatCard title="Stale Sensors" value={staleCount} subtitle={`> ${thresholdMinutes} min old`} icon={<AlertTriangle className="w-5 h-5" />} />
        <StatCard
          title="Stale Rate"
          value={`${((staleCount / Math.max(1, stalenessInfo.length)) * 100).toFixed(1)}%`}
          subtitle="Sensors needing attention"
          icon={<Timer className="w-5 h-5" />}
        />
        <StatCard title="Total Sensors" value={stalenessInfo.length} subtitle="In network" icon={<Clock className="w-5 h-5" />} />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Staleness Distribution" subtitle="Sensors grouped by freshness">
          <div className="h-64 flex items-center justify-center">
            <ResponsiveContainer width="100%" height="100%">
              <PieChart>
                <Pie
                  data={pieData}
                  cx="50%"
                  cy="50%"
                  innerRadius={60}
                  outerRadius={80}
                  paddingAngle={2}
                  dataKey="value"
                  label={({ name, percent }) => `${name} (${((percent ?? 0) * 100).toFixed(0)}%)`}
                >
                  {pieData.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={entry.color} />
                  ))}
                </Pie>
                <Tooltip
                  contentStyle={{
                    backgroundColor: '#1F2937',
                    border: '1px solid #374151',
                    borderRadius: '8px',
                    color: '#F9FAFB',
                  }}
                />
              </PieChart>
            </ResponsiveContainer>
          </div>
        </Card>

        <Card title="Time Since Last Reading" subtitle="Distribution by time buckets">
          <div className="h-64">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={distribution}>
                <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
                <XAxis dataKey="label" stroke="#9CA3AF" fontSize={12} />
                <YAxis stroke="#9CA3AF" fontSize={12} />
                <Tooltip
                  contentStyle={{
                    backgroundColor: '#1F2937',
                    border: '1px solid #374151',
                    borderRadius: '8px',
                    color: '#F9FAFB',
                  }}
                />
                <Bar dataKey="count" fill="#3B82F6" radius={[4, 4, 0, 0]}>
                  {distribution.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={index < 2 ? '#10B981' : index < 3 ? '#F59E0B' : '#EF4444'} />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </Card>
      </div>

      <Card title="Sensor Staleness Details" subtitle={filterStale ? 'Showing stale sensors only' : 'All sensors'}>
        <Table columns={columns} data={displayData.sort((a, b) => b.stalenessSeconds - a.stalenessSeconds)} keyExtractor={(row) => row.sensorAddress} />
      </Card>
    </div>
  );
}
