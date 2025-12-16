import { useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Badge, ProgressBar } from '~/components/ui/Badge';
import { useDeviceUptime } from '~/hooks/useAnalytics';
import { formatAddress, formatPercent } from '~/lib/utils';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid, Cell } from 'recharts';
import { Zap, AlertTriangle, CheckCircle, Clock } from 'lucide-react';

export function UptimeView() {
  const { uptimeInfo, avgUptime } = useDeviceUptime(5); // 5 minutes expected cadence

  const chartData = useMemo(() => {
    return uptimeInfo
      .sort((a, b) => a.uptimePercentage - b.uptimePercentage)
      .slice(0, 20)
      .map((u) => ({
        name: `#${u.sensorId.toString()}`,
        uptime: u.uptimePercentage,
        address: u.sensorAddress,
      }));
  }, [uptimeInfo]);

  const healthySensors = uptimeInfo.filter((u) => u.uptimePercentage >= 95);
  const warningsSensors = uptimeInfo.filter((u) => u.uptimePercentage >= 80 && u.uptimePercentage < 95);
  const problematicSensors = uptimeInfo.filter((u) => u.uptimePercentage < 80);

  const columns = [
    {
      header: 'Sensor',
      accessor: (row: (typeof uptimeInfo)[0]) => (
        <div>
          <span className="font-medium text-gray-900 dark:text-white">Sensor #{row.sensorId.toString()}</span>
          <p className="text-xs text-gray-500 font-mono">{formatAddress(row.sensorAddress)}</p>
        </div>
      ),
    },
    {
      header: 'Period',
      accessor: (row: (typeof uptimeInfo)[0]) => {
        const duration = (row.lastTimestamp ?? 0) - (row.firstTimestamp ?? 0);
        const days = Math.floor(duration / 86400);
        const hours = Math.floor((duration % 86400) / 3600);
        return `${days}d ${hours}h`;
      },
    },
    {
      header: 'Expected',
      accessor: (row: (typeof uptimeInfo)[0]) => row.expectedReadings.toLocaleString(),
    },
    {
      header: 'Actual',
      accessor: (row: (typeof uptimeInfo)[0]) => <span className="text-blue-600 dark:text-blue-400">{row.actualReadings.toLocaleString()}</span>,
    },
    {
      header: 'Gaps',
      accessor: (row: (typeof uptimeInfo)[0]) => (
        <Badge variant={row.gaps.length === 0 ? 'success' : 'warning'}>
          {row.gaps.length} gap{row.gaps.length !== 1 ? 's' : ''}
        </Badge>
      ),
    },
    {
      header: 'Uptime',
      accessor: (row: (typeof uptimeInfo)[0]) => (
        <div className="flex items-center gap-2">
          <ProgressBar
            value={row.uptimePercentage}
            max={100}
            size="sm"
            variant={row.uptimePercentage >= 95 ? 'success' : row.uptimePercentage >= 80 ? 'warning' : 'danger'}
            className="w-24"
          />
          <span className="text-sm font-medium">{formatPercent(row.uptimePercentage)}</span>
        </div>
      ),
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Device Uptime & Availability</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Monitor sensor availability and detect reporting gaps</p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Average Uptime" value={formatPercent(avgUptime)} subtitle="Across all sensors" icon={<Zap className="w-5 h-5" />} />
        <StatCard title="Healthy Sensors" value={healthySensors.length} subtitle="> 95% uptime" icon={<CheckCircle className="w-5 h-5" />} />
        <StatCard title="Warning Sensors" value={warningsSensors.length} subtitle="80-95% uptime" icon={<AlertTriangle className="w-5 h-5" />} />
        <StatCard title="Problematic" value={problematicSensors.length} subtitle="< 80% uptime" icon={<Clock className="w-5 h-5" />} />
      </div>

      <Card title="Uptime Distribution" subtitle="Top 20 sensors with lowest uptime">
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={chartData} layout="vertical" margin={{ left: 60 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
              <XAxis type="number" domain={[0, 100]} stroke="#9CA3AF" fontSize={12} />
              <YAxis type="category" dataKey="name" stroke="#9CA3AF" fontSize={12} width={50} />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#1F2937',
                  border: '1px solid #374151',
                  borderRadius: '8px',
                  color: '#F9FAFB',
                }}
                formatter={(value: number) => `${value.toFixed(1)}%`}
              />
              <Bar dataKey="uptime" fill="#3B82F6" radius={[0, 4, 4, 0]}>
                {chartData.map((entry, index) => (
                  <Cell key={`cell-${index}`} fill={entry.uptime >= 95 ? '#10B981' : entry.uptime >= 80 ? '#F59E0B' : '#EF4444'} />
                ))}
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Uptime Details" subtitle="All sensors with availability metrics">
        <Table columns={columns} data={uptimeInfo.sort((a, b) => a.uptimePercentage - b.uptimePercentage)} keyExtractor={(row) => row.sensorAddress} />
      </Card>
    </div>
  );
}
