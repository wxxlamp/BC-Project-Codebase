import { useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Badge } from '~/components/ui/Badge';
import { useTopNLists } from '~/hooks/useAnalytics';
import { formatAddress } from '~/lib/utils';
import { TrendingUp, TrendingDown, Zap, Award, AlertTriangle, Activity } from 'lucide-react';

export function TopNListsView() {
  const { byReadingCount, byHighestValue, byLowestValue, topValidators, byMostStale } = useTopNLists(10);

  const listColumns = [
    {
      header: 'Rank',
      accessor: (_: any, idx: number) => <Badge variant="info">#{idx + 1}</Badge>,
    },
    {
      header: 'Sensor',
      accessor: (row: (typeof byReadingCount)[0]) => (
        <div>
          <span className="font-medium text-gray-900 dark:text-white">Sensor #{row.sensorId.toString()}</span>
          <p className="text-xs text-gray-500 font-mono">{formatAddress(row.sensorAddress)}</p>
        </div>
      ),
    },
    {
      header: 'Value',
      accessor: (row: (typeof byReadingCount)[0]) => (
        <span className="text-lg font-semibold text-blue-600 dark:text-blue-400">
          {typeof row.value === 'number' ? (row.value > 1000 ? (row.value / 1000).toFixed(1) + 'K' : row.value) : row.value}
        </span>
      ),
    },
  ];

  const validatorColumns = [
    {
      header: 'Rank',
      accessor: (_: any, idx: number) => <Badge variant="info">#{idx + 1}</Badge>,
    },
    {
      header: 'Validator',
      accessor: (row: (typeof topValidators)[0]) => <span className="font-mono text-sm">{row.sensorAddress}</span>,
    },
    {
      header: 'Validations',
      accessor: (row: (typeof topValidators)[0]) => <span className="text-lg font-semibold text-green-600 dark:text-green-400">{row.value}</span>,
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Top-N Lists</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Ranked lists for readings, validations, relays, and staleness</p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Most Active Sensors" subtitle="Top 10 by reading count" action={<Zap className="w-5 h-5 text-orange-500" />}>
          <Table columns={listColumns} data={byReadingCount} keyExtractor={(row, idx) => `reading-${idx}`} compact />
        </Card>

        <Card title="Highest Values" subtitle="Top 10 latest sensor readings" action={<TrendingUp className="w-5 h-5 text-green-500" />}>
          <Table columns={listColumns} data={byHighestValue} keyExtractor={(row, idx) => `highest-${idx}`} compact />
        </Card>

        <Card title="Lowest Values" subtitle="Bottom 10 latest sensor readings" action={<TrendingDown className="w-5 h-5 text-red-500" />}>
          <Table columns={listColumns} data={byLowestValue} keyExtractor={(row, idx) => `lowest-${idx}`} compact />
        </Card>

        {topValidators.length > 0 && (
          <Card title="Top Validators" subtitle="Most active validators by count" action={<Award className="w-5 h-5 text-purple-500" />}>
            <Table columns={validatorColumns} data={topValidators} keyExtractor={(row, idx) => `validator-${idx}`} compact />
          </Card>
        )}

        <Card title="Stale Sensors" subtitle="Top 10 most stale devices" action={<AlertTriangle className="w-5 h-5 text-red-500" />}>
          <Table
            columns={[
              {
                header: 'Rank',
                accessor: (_: any, idx: number) => <Badge variant="danger">#{idx + 1}</Badge>,
              },
              {
                header: 'Sensor',
                accessor: (row: (typeof byMostStale)[0]) => (
                  <div>
                    <span className="font-medium text-gray-900 dark:text-white">Sensor #{row.sensorId.toString()}</span>
                    <p className="text-xs text-gray-500 font-mono">{formatAddress(row.sensorAddress)}</p>
                  </div>
                ),
              },
              {
                header: 'Staleness',
                accessor: (row: (typeof byMostStale)[0]) => {
                  const seconds = row.value;
                  const days = Math.floor(seconds / 86400);
                  const hours = Math.floor((seconds % 86400) / 3600);
                  const minutes = Math.floor((seconds % 3600) / 60);
                  if (days > 0) return `${days}d ${hours}h`;
                  if (hours > 0) return `${hours}h ${minutes}m`;
                  return `${minutes}m`;
                },
              },
            ]}
            data={byMostStale}
            keyExtractor={(row, idx) => `stale-${idx}`}
            compact
          />
        </Card>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title="Summary Stats" subtitle="Top list metrics">
          <div className="space-y-4">
            <div className="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg">
              <span className="text-gray-600 dark:text-gray-400">Most active sensor readings</span>
              <span className="text-lg font-semibold text-gray-900 dark:text-white">{byReadingCount[0]?.value.toLocaleString() || 0}</span>
            </div>
            <div className="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg">
              <span className="text-gray-600 dark:text-gray-400">Highest recorded value</span>
              <span className="text-lg font-semibold text-green-600 dark:text-green-400">{byHighestValue[0]?.value.toFixed(2) || 0}</span>
            </div>
            <div className="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg">
              <span className="text-gray-600 dark:text-gray-400">Lowest recorded value</span>
              <span className="text-lg font-semibold text-orange-600 dark:text-orange-400">{byLowestValue[0]?.value.toFixed(2) || 0}</span>
            </div>
            <div className="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg">
              <span className="text-gray-600 dark:text-gray-400">Most stale sensor</span>
              <span className="text-lg font-semibold text-red-600 dark:text-red-400">
                {byMostStale[0]
                  ? (() => {
                      const seconds = byMostStale[0].value;
                      const days = Math.floor(seconds / 86400);
                      return days > 0 ? `${days}d` : `${Math.floor(seconds / 3600)}h`;
                    })()
                  : '—'}
              </span>
            </div>
            {topValidators.length > 0 && (
              <div className="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg">
                <span className="text-gray-600 dark:text-gray-400">Top validator validations</span>
                <span className="text-lg font-semibold text-purple-600 dark:text-purple-400">{topValidators[0]?.value || 0}</span>
              </div>
            )}
          </div>
        </Card>
      </div>
    </div>
  );
}
