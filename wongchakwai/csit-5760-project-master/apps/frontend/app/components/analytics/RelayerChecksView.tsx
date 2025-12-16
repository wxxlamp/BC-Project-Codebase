import { useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Badge } from '~/components/ui/Badge';
import { useRelayerStats } from '~/hooks/useAnalytics';
import { formatAddress, formatPercent } from '~/lib/utils';
import { PieChart, Pie, Cell, ResponsiveContainer, BarChart, Bar, XAxis, YAxis, Tooltip, CartesianGrid } from 'recharts';
import { Radio, Server, AlertTriangle, Zap } from 'lucide-react';

export function RelayerChecksView() {
  const { totalSubmissions, deviceSubmissions, relayerSubmissions, devicePercentage, relayerPercentage, relayerStats, abnormalRelayers } = useRelayerStats();

  const pieData = [
    { name: 'Direct Device', value: deviceSubmissions, color: '#10B981' },
    { name: 'Relayed', value: relayerSubmissions, color: '#3B82F6' },
  ];

  const relayerChartData = useMemo(() => {
    return relayerStats.slice(0, 10).map((r) => ({
      name: formatAddress(r.address, 4),
      submissions: r.submissions,
      percentage: r.percentage,
      fullAddress: r.address,
    }));
  }, [relayerStats]);

  const columns = [
    {
      header: 'Relayer Address',
      accessor: (row: (typeof relayerStats)[0]) => <span className="font-mono text-sm">{row.address}</span>,
    },
    {
      header: 'Submissions',
      accessor: (row: (typeof relayerStats)[0]) => <span className="font-semibold">{row.submissions.toLocaleString()}</span>,
    },
    {
      header: 'Share',
      accessor: (row: (typeof relayerStats)[0]) => (
        <div className="flex items-center gap-2">
          <div className="w-24 h-2 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
            <div className={`h-full rounded-full ${row.percentage > 50 ? 'bg-red-500' : 'bg-blue-500'}`} style={{ width: `${row.percentage}%` }} />
          </div>
          <span className="text-sm">{formatPercent(row.percentage)}</span>
        </div>
      ),
    },
    {
      header: 'Status',
      accessor: (row: (typeof relayerStats)[0]) =>
        row.percentage > 50 ? (
          <Badge variant="danger">Abnormal Activity</Badge>
        ) : row.percentage > 25 ? (
          <Badge variant="warning">High Activity</Badge>
        ) : (
          <Badge variant="success">Normal</Badge>
        ),
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Signature / Relayer Checks</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Monitor submission sources and detect abnormal relayer activity</p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Total Submissions" value={totalSubmissions.toLocaleString()} subtitle="All reading submissions" icon={<Zap className="w-5 h-5" />} />
        <StatCard
          title="Direct Device"
          value={deviceSubmissions.toLocaleString()}
          subtitle={formatPercent(devicePercentage) + ' of total'}
          icon={<Radio className="w-5 h-5" />}
        />
        <StatCard
          title="Relayed"
          value={relayerSubmissions.toLocaleString()}
          subtitle={formatPercent(relayerPercentage) + ' of total'}
          icon={<Server className="w-5 h-5" />}
        />
        <StatCard title="Abnormal Relayers" value={abnormalRelayers.length} subtitle="> 50% share of submissions" icon={<AlertTriangle className="w-5 h-5" />} />
      </div>

      {abnormalRelayers.length > 0 && (
        <div className="p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg">
          <div className="flex items-start gap-3">
            <AlertTriangle className="w-5 h-5 text-red-600 dark:text-red-400 mt-0.5" />
            <div>
              <h3 className="font-medium text-red-800 dark:text-red-200">Abnormal Relayer Activity Detected</h3>
              <p className="text-sm text-red-700 dark:text-red-300 mt-1">
                {abnormalRelayers.length} relayer(s) account for more than 50% of all submissions. This may indicate centralization risks or potential issues with device
                connectivity.
              </p>
              <div className="mt-2 space-y-1">
                {abnormalRelayers.map((r) => (
                  <div key={r.address} className="text-sm font-mono text-red-600 dark:text-red-400">
                    {r.address} — {formatPercent(r.percentage)} ({r.submissions} submissions)
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Submission Source Distribution" subtitle="Device vs Relayed submissions">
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

        <Card title="Top Relayers by Submissions" subtitle="Top 10 relayer addresses">
          <div className="h-64">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={relayerChartData} layout="vertical" margin={{ left: 80 }}>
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
                    if (name === 'submissions') return [value.toLocaleString(), 'Submissions'];
                    return [value, name];
                  }}
                />
                <Bar dataKey="submissions" fill="#3B82F6" radius={[0, 4, 4, 0]}>
                  {relayerChartData.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={entry.percentage > 50 ? '#EF4444' : '#3B82F6'} />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </Card>
      </div>

      {relayerStats.length > 0 && (
        <Card title="All Relayers" subtitle="Complete relayer statistics">
          <Table columns={columns} data={relayerStats} keyExtractor={(row) => row.address} />
        </Card>
      )}

      {relayerStats.length === 0 && (
        <Card>
          <div className="text-center py-12">
            <Server className="w-12 h-12 text-gray-400 mx-auto mb-4" />
            <h3 className="text-lg font-medium text-gray-900 dark:text-white">No Relayer Data</h3>
            <p className="text-gray-500 dark:text-gray-400 mt-1">
              All submissions appear to be from device addresses directly, or no submission events have been indexed yet.
            </p>
          </div>
        </Card>
      )}
    </div>
  );
}
