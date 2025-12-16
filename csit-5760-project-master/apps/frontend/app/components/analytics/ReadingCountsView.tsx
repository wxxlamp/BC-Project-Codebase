import { useState, useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { TimeWindowSelector } from './TimeWindowSelector';
import { useReadingCounts } from '~/hooks/useAnalytics';
import { getTimeRange, formatAddress, formatNumber } from '~/lib/utils';
import type { TimeWindow, TimeRange } from '~/types';
import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, Cell } from 'recharts';
import { Activity, TrendingUp, Database, Layers } from 'lucide-react';

export function ReadingCountsView() {
  const [timeWindow, setTimeWindow] = useState<TimeWindow>('24h');
  const [customStart, setCustomStart] = useState<number>();
  const [customEnd, setCustomEnd] = useState<number>();
  const [timeRange, setTimeRange] = useState<TimeRange>(getTimeRange('24h'));

  const { perSensor, globalTotal, globalInWindow, avgReadingsPerSensor } = useReadingCounts(timeRange);

  const chartData = useMemo(() => {
    return perSensor
      .map((s) => ({
        name: `#${s.sensorId.toString()}`,
        total: s.totalReadings,
        inWindow: s.readingsInWindow,
        address: s.sensorAddress,
      }))
      .sort((a, b) => b.total - a.total)
      .slice(0, 20);
  }, [perSensor]);

  const handleTimeRangeChange = (newRange: TimeRange) => {
    setTimeRange(newRange);
    setTimeWindow(newRange.window);
    if (newRange.window === 'custom') {
      setCustomStart(newRange.startTime);
      setCustomEnd(newRange.endTime);
    }
  };

  const columns = [
    {
      header: 'Sensor',
      accessor: (row: (typeof perSensor)[0]) => (
        <div>
          <span className="font-medium text-gray-900 dark:text-white">Sensor #{row.sensorId.toString()}</span>
          <p className="text-xs text-gray-500 font-mono">{formatAddress(row.sensorAddress)}</p>
        </div>
      ),
    },
    {
      header: 'Total Readings',
      accessor: (row: (typeof perSensor)[0]) => <span className="font-semibold">{row.totalReadings.toLocaleString()}</span>,
    },
    {
      header: `In Window (${timeWindow})`,
      accessor: (row: (typeof perSensor)[0]) => <span className="text-blue-600 dark:text-blue-400">{row.readingsInWindow.toLocaleString()}</span>,
    },
    {
      header: 'Readings/Hour',
      accessor: (row: (typeof perSensor)[0]) => row.readingsPerHour.toFixed(2),
    },
  ];

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Reading Counts</h2>
          <p className="text-gray-500 dark:text-gray-400 mt-1">Monitor sensor reading volume and activity</p>
        </div>
        <TimeWindowSelector
          value={timeWindow}
          onChange={handleTimeRangeChange}
          customStart={customStart}
          customEnd={customEnd}
          onCustomStartChange={setCustomStart}
          onCustomEndChange={setCustomEnd}
        />
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Total Readings" value={formatNumber(globalTotal, 0)} subtitle="All time" icon={<Database className="w-5 h-5" />} />
        <StatCard title={`Readings (${timeWindow})`} value={formatNumber(globalInWindow, 0)} subtitle="In selected window" icon={<Activity className="w-5 h-5" />} />
        <StatCard title="Avg per Sensor" value={formatNumber(avgReadingsPerSensor, 1)} subtitle="Readings per sensor" icon={<TrendingUp className="w-5 h-5" />} />
        <StatCard
          title="Active Sensors"
          value={perSensor.filter((s) => s.readingsInWindow > 0).length}
          subtitle={`of ${perSensor.length} total`}
          icon={<Layers className="w-5 h-5" />}
        />
      </div>

      <Card title="Readings Distribution" subtitle="Top 20 sensors by reading count">
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={chartData} layout="vertical" margin={{ left: 60 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
              <XAxis type="number" stroke="#9CA3AF" fontSize={12} />
              <YAxis type="category" dataKey="name" stroke="#9CA3AF" fontSize={12} width={50} />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#1F2937',
                  border: '1px solid #374151',
                  borderRadius: '8px',
                  color: '#F9FAFB',
                }}
                formatter={(value: number, name: string) => [value.toLocaleString(), name === 'total' ? 'Total' : 'In Window']}
              />
              <Bar dataKey="total" name="Total" fill="#3B82F6" radius={[0, 4, 4, 0]} />
              <Bar dataKey="inWindow" name="In Window" fill="#10B981" radius={[0, 4, 4, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Sensor Details" subtitle="All sensors with reading counts">
        <Table columns={columns} data={perSensor.sort((a, b) => b.totalReadings - a.totalReadings)} keyExtractor={(row) => row.sensorAddress} />
      </Card>
    </div>
  );
}
