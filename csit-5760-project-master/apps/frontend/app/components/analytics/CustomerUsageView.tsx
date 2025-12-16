import { useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { useCustomerUsage } from '~/hooks/useAnalytics';
import type { TimeRange } from '~/types';
import { TimeWindowSelector } from './TimeWindowSelector';
import { getTimeRange, formatAddress, formatPercent } from '~/lib/utils';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid, Legend } from 'recharts';
import { Users, Layers, TrendingUp, Database } from 'lucide-react';
import { useState } from 'react';
import type { TimeWindow } from '~/types';

export function CustomerUsageView() {
  const [timeWindow, setTimeWindow] = useState<TimeWindow>('24h');
  const [customStart, setCustomStart] = useState<number>();
  const [customEnd, setCustomEnd] = useState<number>();
  const [timeRange, setTimeRange] = useState<TimeRange>(getTimeRange('24h'));

  const customerUsage = useCustomerUsage(timeRange);

  const handleTimeRangeChange = (newRange: TimeRange) => {
    setTimeRange(newRange);
    setTimeWindow(newRange.window);
    if (newRange.window === 'custom') {
      setCustomStart(newRange.startTime);
      setCustomEnd(newRange.endTime);
    }
  };

  const chartData = useMemo(() => {
    return customerUsage.slice(0, 15).map((c) => ({
      name: formatAddress(c.owner, 4),
      readings: c.totalReadings,
      sensors: c.sensorCount,
      avgPerSensor: c.avgReadingsPerSensor,
      owner: c.owner,
    }));
  }, [customerUsage]);

  const topCustomer = customerUsage[0];
  const totalReadings = customerUsage.reduce((sum, c) => sum + c.totalReadings, 0);
  const totalSensors = customerUsage.reduce((sum, c) => sum + c.sensorCount, 0);

  const columns = [
    {
      header: 'Owner',
      accessor: (row: (typeof customerUsage)[0]) => <span className="font-mono text-sm">{row.owner}</span>,
    },
    {
      header: 'Sensors',
      accessor: (row: (typeof customerUsage)[0]) => <span className="font-semibold">{row.sensorCount}</span>,
    },
    {
      header: 'Total Readings',
      accessor: (row: (typeof customerUsage)[0]) => <span className="text-blue-600 dark:text-blue-400">{row.totalReadings.toLocaleString()}</span>,
    },
    {
      header: 'Avg per Sensor',
      accessor: (row: (typeof customerUsage)[0]) => row.avgReadingsPerSensor.toFixed(2),
    },
    {
      header: 'Share',
      accessor: (row: (typeof customerUsage)[0]) => {
        const percentage = totalReadings > 0 ? (row.totalReadings / totalReadings) * 100 : 0;
        return formatPercent(percentage);
      },
    },
  ];

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Per-Customer Usage</h2>
          <p className="text-gray-500 dark:text-gray-400 mt-1">Aggregate consumption by owner and device</p>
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
        <StatCard title="Total Customers" value={customerUsage.length} subtitle="Unique owners" icon={<Users className="w-5 h-5" />} />
        <StatCard title="Total Sensors" value={totalSensors} subtitle="Across all customers" icon={<Layers className="w-5 h-5" />} />
        <StatCard title="Total Readings" value={totalReadings.toLocaleString()} subtitle={`In window (${timeWindow})`} icon={<Database className="w-5 h-5" />} />
        {topCustomer && (
          <StatCard
            title="Top Customer"
            value={topCustomer.totalReadings.toLocaleString()}
            subtitle={`${topCustomer.sensorCount} sensors`}
            icon={<TrendingUp className="w-5 h-5" />}
          />
        )}
      </div>

      <Card title="Usage by Customer" subtitle="Top 15 customers by reading count">
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={chartData} layout="vertical" margin={{ left: 80 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
              <XAxis type="number" stroke="#9CA3AF" fontSize={12} />
              <YAxis type="category" dataKey="name" stroke="#9CA3AF" fontSize={12} width={70} />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#1F2937',
                  border: '1px solid #374151',
                  borderRadius: '8px',
                  color: '#F9FAFB',
                }}
                formatter={(value: number, name: string) => {
                  if (name === 'readings') return [value.toLocaleString(), 'Readings'];
                  if (name === 'sensors') return [value, 'Sensors'];
                  return [value.toFixed(1), 'Avg'];
                }}
              />
              <Legend />
              <Bar dataKey="readings" name="Readings" fill="#3B82F6" radius={[0, 4, 4, 0]} />
              <Bar dataKey="avgPerSensor" name="Avg per Sensor" fill="#10B981" radius={[0, 4, 4, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Customer Details" subtitle="Usage statistics per owner">
        <Table columns={columns} data={customerUsage} keyExtractor={(row) => row.owner} />
      </Card>
    </div>
  );
}
