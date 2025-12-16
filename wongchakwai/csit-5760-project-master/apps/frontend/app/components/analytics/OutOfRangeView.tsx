import { useState, useMemo } from 'react';
import { Card, StatCard } from '~/components/ui/Card';
import { Table } from '~/components/ui/Table';
import { Input } from '~/components/ui/Input';
import { Badge, ProgressBar } from '~/components/ui/Badge';
import { useOutOfRangeDetection } from '~/hooks/useAnalytics';
import { formatAddress, formatPercent, formatValue } from '~/lib/utils';
import type { SensorRangeConfig } from '~/types';
import { AlertTriangle, CheckCircle, TrendingDown, TrendingUp } from 'lucide-react';

export function OutOfRangeView() {
  const [rangeConfigs, setRangeConfigs] = useState<SensorRangeConfig[]>([]);
  const [expandedSensor, setExpandedSensor] = useState<string | null>(null);
  const [newConfig, setNewConfig] = useState({
    sensorAddress: '',
    minValue: 0,
    maxValue: 100,
    fixedPoint: 0,
  });

  const { results, totalOutOfRange, sensorsWithOutOfRange } = useOutOfRangeDetection(rangeConfigs);

  const handleAddConfig = () => {
    if (newConfig.sensorAddress && newConfig.minValue < newConfig.maxValue) {
      setRangeConfigs([...rangeConfigs, newConfig]);
      setNewConfig({
        sensorAddress: '',
        minValue: 0,
        maxValue: 100,
        fixedPoint: 0,
      });
    }
  };

  const handleRemoveConfig = (address: string) => {
    setRangeConfigs(rangeConfigs.filter((c) => c.sensorAddress !== address));
  };

  const configuredSensors = results.filter((r) => r.hasConfig);
  const unconfiguredSensors = results.filter((r) => !r.hasConfig);

  const columns = [
    {
      header: 'Sensor',
      accessor: (row: (typeof results)[0]) => (
        <div>
          <span className="font-medium text-gray-900 dark:text-white">Sensor #{row.sensorId.toString()}</span>
          <p className="text-xs text-gray-500 font-mono">{formatAddress(row.sensorAddress)}</p>
        </div>
      ),
    },
    {
      header: 'Config',
      accessor: (row: (typeof results)[0]) =>
        row.hasConfig ? (
          <span className="text-sm">
            {row.minValue} - {row.maxValue}
          </span>
        ) : (
          <Badge variant="default">Not Configured</Badge>
        ),
    },
    {
      header: 'Out of Range',
      accessor: (row: (typeof results)[0]) => (
        <span className={row.outOfRangeCount > 0 ? 'text-red-600 dark:text-red-400' : 'text-green-600 dark:text-green-400'}>{row.outOfRangeCount} readings</span>
      ),
    },
    {
      header: 'Percentage',
      accessor: (row: (typeof results)[0]) =>
        row.hasConfig ? (
          <div className="flex items-center gap-2">
            <ProgressBar
              value={row.outOfRangePercentage}
              max={100}
              size="sm"
              variant={row.outOfRangePercentage === 0 ? 'success' : row.outOfRangePercentage < 5 ? 'warning' : 'danger'}
              className="w-20"
            />
            <span className="text-sm">{formatPercent(row.outOfRangePercentage)}</span>
          </div>
        ) : (
          <span className="text-gray-400">—</span>
        ),
    },
  ];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-gray-900 dark:text-white">Out-of-Range Detection</h2>
        <p className="text-gray-500 dark:text-gray-400 mt-1">Configure expected ranges and detect anomalous readings</p>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard title="Total Out of Range" value={totalOutOfRange.toLocaleString()} subtitle="Across all sensors" icon={<AlertTriangle className="w-5 h-5" />} />
        <StatCard title="Sensors with Issues" value={sensorsWithOutOfRange.length} subtitle="Have out-of-range readings" icon={<TrendingDown className="w-5 h-5" />} />
        <StatCard title="Configured Sensors" value={configuredSensors.length} subtitle="With range limits set" icon={<CheckCircle className="w-5 h-5" />} />
        <StatCard title="Unconfigured" value={unconfiguredSensors.length} subtitle="Need configuration" icon={<TrendingUp className="w-5 h-5" />} />
      </div>

      <Card title="Configure Sensor Ranges" subtitle="Set expected min/max values for sensors">
        <div className="space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-3">
            <Input
              label="Sensor Address"
              value={newConfig.sensorAddress}
              onChange={(e) => setNewConfig({ ...newConfig, sensorAddress: e.target.value })}
              placeholder="0x..."
              className="text-sm"
            />
            <Input
              label="Min Value"
              type="number"
              value={newConfig.minValue}
              onChange={(e) => setNewConfig({ ...newConfig, minValue: parseFloat(e.target.value) })}
              step="0.01"
              className="text-sm"
            />
            <Input
              label="Max Value"
              type="number"
              value={newConfig.maxValue}
              onChange={(e) => setNewConfig({ ...newConfig, maxValue: parseFloat(e.target.value) })}
              step="0.01"
              className="text-sm"
            />
            <Input
              label="Fixed Point"
              type="number"
              value={newConfig.fixedPoint}
              onChange={(e) => setNewConfig({ ...newConfig, fixedPoint: parseInt(e.target.value) })}
              className="text-sm"
            />
            <div className="flex items-end">
              <button onClick={handleAddConfig} className="w-full px-4 py-2.5 bg-blue-600 text-white rounded-lg font-medium hover:bg-blue-700 transition-colors text-sm">
                Add
              </button>
            </div>
          </div>

          {rangeConfigs.length > 0 && (
            <div className="border-t border-gray-200 dark:border-gray-700 pt-4">
              <h4 className="font-medium text-gray-900 dark:text-white mb-3">Active Configurations</h4>
              <div className="space-y-2">
                {rangeConfigs.map((config) => (
                  <div key={config.sensorAddress} className="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg">
                    <div className="text-sm">
                      <span className="font-mono">{formatAddress(config.sensorAddress)}</span>
                      <span className="text-gray-500 dark:text-gray-400 ml-2">
                        {config.minValue} - {config.maxValue}
                      </span>
                    </div>
                    <button
                      onClick={() => handleRemoveConfig(config.sensorAddress)}
                      className="text-red-600 hover:text-red-700 dark:text-red-400 dark:hover:text-red-300 text-sm font-medium"
                    >
                      Remove
                    </button>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      </Card>

      {configuredSensors.length > 0 && (
        <Card title="Range Validation Results" subtitle="Sensors with configured ranges">
          <Table columns={columns} data={configuredSensors.sort((a, b) => b.outOfRangeCount - a.outOfRangeCount)} keyExtractor={(row) => row.sensorAddress} />
        </Card>
      )}

      {sensorsWithOutOfRange.length > 0 && (
        <Card title="Recent Out-of-Range Examples" subtitle="Last 10 readings per sensor">
          <div className="space-y-6">
            {sensorsWithOutOfRange.slice(0, 5).map((sensor) => (
              <div key={sensor.sensorAddress} className="border-t border-gray-200 dark:border-gray-700 pt-4 first:border-t-0 first:pt-0">
                <div
                  className="cursor-pointer flex items-center justify-between p-3 bg-red-50 dark:bg-red-900/20 rounded-lg mb-3"
                  onClick={() => setExpandedSensor(expandedSensor === sensor.sensorAddress ? null : sensor.sensorAddress)}
                >
                  <div>
                    <h4 className="font-medium text-gray-900 dark:text-white">Sensor #{sensor.sensorId.toString()}</h4>
                    <p className="text-xs text-gray-500 font-mono">{formatAddress(sensor.sensorAddress)}</p>
                  </div>
                  <Badge variant="danger">{sensor.outOfRangeCount} out of range</Badge>
                </div>

                {expandedSensor === sensor.sensorAddress && (
                  <div className="ml-3 space-y-2">
                    {sensor.recentOutOfRange.map((reading, idx) => (
                      <div key={idx} className="text-sm text-gray-600 dark:text-gray-400 p-2 bg-gray-50 dark:bg-gray-800/50 rounded">
                        <span className="font-mono text-red-600 dark:text-red-400">{reading.value}</span>
                        {' at '}
                        <span className="font-mono text-gray-500">{new Date(reading.timestamp * 1000).toLocaleString()}</span>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            ))}
          </div>
        </Card>
      )}
    </div>
  );
}
