import { useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { useSubmissionLatency } from '~/hooks/useAnalytics';
import { formatAddress } from '~/lib/utils';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid, Legend, ComposedChart, Line } from 'recharts';
import { Clock, TrendingUp, Activity, AlertTriangle } from 'lucide-react';

export function LatencyView() {
  const { perSensor, globalHistogram, globalAvgLatencyMs } = useSubmissionLatency();

  const chartData = useMemo(() => {
    return perSensor
      .sort((a, b) => b.avgLatencyMs - a.avgLatencyMs)
      .slice(0, 15)
      .map((s) => ({
        name: formatAddress(s.sensorAddress, 4),
        avg: s.avgLatencyMs,
        min: s.minLatencyMs,
        max: s.maxLatencyMs,
        address: s.sensorAddress,
      }));
  }, [perSensor]);

  const histogramData = globalHistogram.map((h) => ({
    range: h.range,
    count: h.count,
  }));

  const maxLatency = Math.max(...perSensor.map((s) => s.maxLatencyMs), 1);
  const slowSensors = perSensor.filter((s) => s.avgLatencyMs > globalAvgLatencyMs * 1.5);

  const columns = [
    {
      header: 'Sensor',
      accessor: (row: (typeof perSensor)[0]) => <span className="font-mono text-sm">{row.sensorAddress}</span>,
    },
    {
      header: 'Min',
      accessor: (row: (typeof perSensor)[0]) => `${row.minLatencyMs.toFixed(0)}ms`,
    },
    {
      header: 'Avg',
      accessor: (row: (typeof perSensor)[0]) => (
        <span className={row.avgLatencyMs > globalAvgLatencyMs * 1.5 ? 'text-red-600 dark:text-red-400 font-medium' : ''}>{row.avgLatencyMs.toFixed(0)}ms</span>
      ),
    },
    {
      header: 'Max',
      accessor: (row: (typeof perSensor)[0]) => `${row.maxLatencyMs.toFixed(0)}ms`,
    },
    {
      header: 'Median',
      accessor: (row: (typeof perSensor)[0]) => `${row.medianLatencyMs.toFixed(0)}ms`,
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Submission Latency</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Analyze time between reading timestamp and on-chain transaction</p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Global Average" value={`${globalAvgLatencyMs.toFixed(0)}ms`} subtitle="Across all readings" icon={<Clock className="w-5 h-5" />} />
        <StatCard title="Highest Latency" value={`${maxLatency.toFixed(0)}ms`} subtitle="Any sensor" icon={<TrendingUp className="w-5 h-5" />} />
        <StatCard title="Slow Sensors" value={slowSensors.length} subtitle={`> 1.5x average`} icon={<AlertTriangle className="w-5 h-5" />} />
        <StatCard title="Measured" value={perSensor.length} subtitle="Sensors with data" icon={<Activity className="w-5 h-5" />} />
      </div>

      <Card title="Latency Distribution" subtitle="Global histogram of submission latency">
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={histogramData}>
              <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
              <XAxis dataKey="range" stroke="#9CA3AF" fontSize={12} angle={-45} textAnchor="end" height={80} />
              <YAxis stroke="#9CA3AF" fontSize={12} />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#1F2937',
                  border: '1px solid #374151',
                  borderRadius: '8px',
                  color: '#F9FAFB',
                }}
                formatter={(value: number) => [value.toLocaleString(), 'Submissions']}
              />
              <Bar dataKey="count" fill="#3B82F6" radius={[4, 4, 0, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Per-Sensor Latency" subtitle="Top 15 sensors by average latency">
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <ComposedChart data={chartData} layout="vertical" margin={{ left: 100 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
              <XAxis type="number" stroke="#9CA3AF" fontSize={12} />
              <YAxis type="category" dataKey="name" stroke="#9CA3AF" fontSize={12} width={90} />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#1F2937',
                  border: '1px solid #374151',
                  borderRadius: '8px',
                  color: '#F9FAFB',
                }}
                formatter={(value: number) => `${value.toFixed(0)}ms`}
              />
              <Legend />
              <Bar dataKey="min" name="Min" fill="#10B981" radius={[0, 4, 4, 0]} />
              <Bar dataKey="avg" name="Avg" fill="#3B82F6" radius={[0, 4, 4, 0]} />
              <Bar dataKey="max" name="Max" fill="#EF4444" radius={[0, 4, 4, 0]} />
            </ComposedChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Detailed Latency Metrics" subtitle="All sensors with latency measurements">
        <Table columns={columns} data={perSensor.sort((a, b) => b.avgLatencyMs - a.avgLatencyMs)} keyExtractor={(row) => row.sensorAddress} />
      </Card>
    </div>
  );
}
