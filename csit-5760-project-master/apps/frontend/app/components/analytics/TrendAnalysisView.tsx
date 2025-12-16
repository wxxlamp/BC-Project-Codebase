import { useMemo, useState } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Input, Select } from '~/components/ui/Input';
import { useTrendAnalysis } from '~/hooks/useAnalytics';
import { useNetwork } from '~/context/NetworkContext';
import { formatAddress } from '~/lib/utils';
import { LineChart, Line, XAxis, YAxis, Tooltip, ResponsiveContainer, CartesianGrid, Legend, ComposedChart, Scatter, ScatterChart } from 'recharts';
import { TrendingUp, BarChart3, AlertTriangle, Activity } from 'lucide-react';

export function TrendAnalysisView() {
  const { sensorsWithReadings } = useNetwork();
  const [selectedSensor, setSelectedSensor] = useState<string>(sensorsWithReadings[0]?.address || '');
  const [windowSize, setWindowSize] = useState(7);

  const { dataPoints, hasData, sensorId } = useTrendAnalysis(selectedSensor, windowSize);

  const sensor = sensorsWithReadings.find((s) => s.address === selectedSensor);
  const anomalyCount = dataPoints.filter((d) => d.isAnomaly).length;
  const minValue = Math.min(...dataPoints.map((d) => d.value), 0);
  const maxValue = Math.max(...dataPoints.map((d) => d.value), 1);
  const avgValue = dataPoints.length > 0 ? dataPoints.reduce((sum, d) => sum + d.value, 0) / dataPoints.length : 0;

  const chartData = useMemo(() => {
    return dataPoints.map((d) => ({
      timestamp: new Date(d.timestamp * 1000).toLocaleTimeString(),
      value: d.value,
      rollingAvg: d.rollingAvg,
      movingMedian: d.movingMedian,
      isAnomaly: d.isAnomaly,
      timestampRaw: d.timestamp,
    }));
  }, [dataPoints]);

  const anomalies = useMemo(() => {
    return dataPoints
      .map((d, i) => ({ ...d, index: i }))
      .filter((d) => d.isAnomaly)
      .map((a) => ({
        index: a.index,
        timestamp: new Date(a.timestamp * 1000).toLocaleString(),
        value: a.value,
        rollingAvg: a.rollingAvg,
        deviation: Math.abs(a.value - (a.rollingAvg || a.value)),
      }));
  }, [dataPoints]);

  const columns = [
    {
      header: 'Index',
      accessor: (row: (typeof anomalies)[0]) => row.index,
    },
    {
      header: 'Timestamp',
      accessor: (row: (typeof anomalies)[0]) => row.timestamp,
    },
    {
      header: 'Value',
      accessor: (row: (typeof anomalies)[0]) => row.value.toFixed(2),
    },
    {
      header: 'Expected (Avg)',
      accessor: (row: (typeof anomalies)[0]) => (row.rollingAvg || 0).toFixed(2),
    },
    {
      header: 'Deviation',
      accessor: (row: (typeof anomalies)[0]) => <span className="text-red-600 dark:text-red-400 font-medium">{row.deviation.toFixed(2)}</span>,
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Trend Analysis</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Time-series visualization with moving averages and anomaly detection</p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-4 gap-4">
        <div>
          <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Select Sensor</label>
          <select
            value={selectedSensor}
            onChange={(e) => setSelectedSensor(e.target.value)}
            className="w-full px-3 py-2 text-sm rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-2 focus:ring-blue-500/20"
          >
            {sensorsWithReadings.map((s) => (
              <option key={s.address} value={s.address}>
                Sensor #{s.id.toString()} ({formatAddress(s.address)})
              </option>
            ))}
          </select>
        </div>

        <div>
          <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Window Size (points)</label>
          <input
            type="number"
            value={windowSize}
            onChange={(e) => setWindowSize(Math.max(1, parseInt(e.target.value) || 1))}
            min={1}
            className="w-full px-3 py-2 text-sm rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-2 focus:ring-blue-500/20"
          />
        </div>
      </div>

      {hasData ? (
        <>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <StatCard title="Total Readings" value={dataPoints.length} subtitle="In trend" icon={<Activity className="w-5 h-5" />} />
            <StatCard title="Min Value" value={minValue.toFixed(2)} subtitle="Lowest reading" icon={<TrendingUp className="w-5 h-5" />} />
            <StatCard title="Max Value" value={maxValue.toFixed(2)} subtitle="Highest reading" icon={<TrendingUp className="w-5 h-5" />} />
            <StatCard title="Anomalies" value={anomalyCount} subtitle="Detected outliers" icon={<AlertTriangle className="w-5 h-5" />} />
          </div>

          <Card title="Value Trends" subtitle="Reading values with rolling average and moving median">
            <div className="h-96">
              <ResponsiveContainer width="100%" height="100%">
                <ComposedChart data={chartData} margin={{ top: 5, right: 30, left: 0, bottom: 5 }}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#374151" opacity={0.3} />
                  <XAxis dataKey="timestamp" stroke="#9CA3AF" fontSize={12} angle={-45} textAnchor="end" height={80} />
                  <YAxis stroke="#9CA3AF" fontSize={12} />
                  <Tooltip
                    contentStyle={{
                      backgroundColor: '#1F2937',
                      border: '1px solid #374151',
                      borderRadius: '8px',
                      color: '#F9FAFB',
                    }}
                    formatter={(value: unknown) => {
                      if (typeof value === 'number') {
                        return value.toFixed(2);
                      }
                      return JSON.stringify(value);
                    }}
                  />
                  <Legend />
                  <Line type="monotone" dataKey="value" name="Value" stroke="#3B82F6" isAnimationActive={false} dot={false} />
                  <Line type="monotone" dataKey="rollingAvg" name="Rolling Avg" stroke="#10B981" isAnimationActive={false} dot={false} strokeDasharray="5 5" />
                  <Line type="monotone" dataKey="movingMedian" name="Moving Median" stroke="#F59E0B" isAnimationActive={false} dot={false} strokeDasharray="5 5" />
                  <Scatter dataKey="isAnomaly" name="Anomalies" data={chartData.filter((d) => d.isAnomaly)} fill="#EF4444" shape="circle" />
                </ComposedChart>
              </ResponsiveContainer>
            </div>
          </Card>

          {anomalies.length > 0 && (
            <Card title="Detected Anomalies" subtitle="Readings that deviate significantly from trend">
              <Table columns={columns} data={anomalies} keyExtractor={(row) => `${row.timestamp}-${row.value}`} />
            </Card>
          )}
        </>
      ) : (
        <Card>
          <div className="text-center py-12">
            <BarChart3 className="w-12 h-12 text-gray-400 mx-auto mb-4" />
            <h3 className="text-lg font-medium text-gray-900 dark:text-white">No Data</h3>
            <p className="text-gray-500 dark:text-gray-400 mt-1">Selected sensor has no readings or data not yet loaded</p>
          </div>
        </Card>
      )}
    </div>
  );
}
