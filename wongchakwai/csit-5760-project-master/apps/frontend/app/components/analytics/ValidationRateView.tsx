import { useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Badge, ProgressBar } from '~/components/ui/Badge';
import { useValidationStats } from '~/hooks/useAnalytics';
import { formatAddress, formatPercent } from '~/lib/utils';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid, LineChart, Line, PieChart, Pie, Cell } from 'recharts';
import { ShieldCheck, ShieldX, Shield, CheckCircle } from 'lucide-react';

export function ValidationRateView() {
  const { perSensor, perValidator, globalStats } = useValidationStats();

  const sensorChartData = useMemo(() => {
    return perSensor
      .map((s) => ({
        name: `#${s.sensorId.toString()}`,
        rate: s.validationRate,
        validated: s.validatedReadings,
        total: s.totalReadings,
        address: s.sensorAddress,
      }))
      .sort((a, b) => b.rate - a.rate)
      .slice(0, 15);
  }, [perSensor]);

  const validatorChartData = useMemo(() => {
    return perValidator
      .map((v) => ({
        name: formatAddress(v.validator, 4),
        validations: v.validations,
        approved: v.validCount,
        rejected: v.invalidCount,
        approvalRate: v.approvalRate,
        fullAddress: v.validator,
      }))
      .sort((a, b) => b.validations - a.validations);
  }, [perValidator]);

  const pieData = [
    { name: 'Validated', value: globalStats.validatedReadings, color: '#10B981' },
    { name: 'Unvalidated', value: globalStats.totalReadings - globalStats.validatedReadings, color: '#6B7280' },
  ];

  const validInvalidPie = [
    { name: 'Valid', value: globalStats.validReadings, color: '#10B981' },
    { name: 'Invalid', value: globalStats.invalidReadings, color: '#EF4444' },
  ];

  const sensorColumns = [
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
      header: 'Total',
      accessor: (row: (typeof perSensor)[0]) => row.totalReadings.toLocaleString(),
    },
    {
      header: 'Validated',
      accessor: (row: (typeof perSensor)[0]) => <span className="text-green-600 dark:text-green-400">{row.validatedReadings.toLocaleString()}</span>,
    },
    {
      header: 'Valid / Invalid',
      accessor: (row: (typeof perSensor)[0]) => (
        <span>
          <span className="text-green-600">{row.validReadings}</span>
          {' / '}
          <span className="text-red-600">{row.invalidReadings}</span>
        </span>
      ),
    },
    {
      header: 'Rate',
      accessor: (row: (typeof perSensor)[0]) => (
        <div className="flex items-center gap-2">
          <ProgressBar
            value={row.validationRate}
            max={100}
            size="sm"
            variant={row.validationRate > 80 ? 'success' : row.validationRate > 50 ? 'warning' : 'danger'}
            className="w-24"
          />
          <span className="text-sm font-medium">{formatPercent(row.validationRate)}</span>
        </div>
      ),
    },
  ];

  const validatorColumns = [
    {
      header: 'Validator',
      accessor: (row: (typeof validatorChartData)[0]) => <span className="font-mono text-sm">{row.fullAddress}</span>,
    },
    {
      header: 'Validations',
      accessor: (row: (typeof validatorChartData)[0]) => <span className="font-semibold">{row.validations.toLocaleString()}</span>,
    },
    {
      header: 'Approved',
      accessor: (row: (typeof validatorChartData)[0]) => <span className="text-green-600 dark:text-green-400">{row.approved.toLocaleString()}</span>,
    },
    {
      header: 'Rejected',
      accessor: (row: (typeof validatorChartData)[0]) => <span className="text-red-600 dark:text-red-400">{row.rejected.toLocaleString()}</span>,
    },
    {
      header: 'Approval Rate',
      accessor: (row: (typeof validatorChartData)[0]) => (
        <Badge variant={row.approvalRate > 90 ? 'success' : row.approvalRate > 70 ? 'warning' : 'danger'}>{formatPercent(row.approvalRate)}</Badge>
      ),
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Validation Rate</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Track reading validation status and validator activity</p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Total Readings" value={globalStats.totalReadings.toLocaleString()} subtitle="Across all sensors" icon={<Shield className="w-5 h-5" />} />
        <StatCard
          title="Validated"
          value={globalStats.validatedReadings.toLocaleString()}
          subtitle={formatPercent(globalStats.validationRate) + ' of total'}
          icon={<ShieldCheck className="w-5 h-5" />}
        />
        <StatCard title="Valid Readings" value={globalStats.validReadings.toLocaleString()} subtitle="Passed validation" icon={<CheckCircle className="w-5 h-5" />} />
        <StatCard title="Invalid Readings" value={globalStats.invalidReadings.toLocaleString()} subtitle="Failed validation" icon={<ShieldX className="w-5 h-5" />} />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Validation Coverage" subtitle="Readings by validation status">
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

        <Card title="Validation Results" subtitle="Valid vs Invalid readings">
          <div className="h-64 flex items-center justify-center">
            <ResponsiveContainer width="100%" height="100%">
              <PieChart>
                <Pie
                  data={validInvalidPie}
                  cx="50%"
                  cy="50%"
                  innerRadius={60}
                  outerRadius={80}
                  paddingAngle={2}
                  dataKey="value"
                  label={({ name, percent }) => `${name} (${((percent ?? 0) * 100).toFixed(0)}%)`}
                >
                  {validInvalidPie.map((entry, index) => (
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
      </div>

      <Card title="Validation Rate by Sensor" subtitle="Top 15 sensors by validation rate">
        <div className="h-80">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart data={sensorChartData} layout="vertical" margin={{ left: 50 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
              <XAxis type="number" domain={[0, 100]} stroke="#9CA3AF" fontSize={12} />
              <YAxis type="category" dataKey="name" stroke="#9CA3AF" fontSize={12} width={40} />
              <Tooltip
                contentStyle={{
                  backgroundColor: '#1F2937',
                  border: '1px solid #374151',
                  borderRadius: '8px',
                  color: '#F9FAFB',
                }}
                formatter={(value: number) => [`${value.toFixed(1)}%`, 'Validation Rate']}
              />
              <Bar dataKey="rate" fill="#10B981" radius={[0, 4, 4, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Per-Sensor Validation" subtitle="Detailed validation statistics">
        <Table columns={sensorColumns} data={perSensor.sort((a, b) => b.validationRate - a.validationRate)} keyExtractor={(row) => row.sensorAddress} />
      </Card>

      {validatorChartData.length > 0 && (
        <Card title="Validator Activity" subtitle="Validation statistics by validator">
          <Table columns={validatorColumns} data={validatorChartData} keyExtractor={(row) => row.fullAddress} />
        </Card>
      )}
    </div>
  );
}
