import { useState } from 'react';
import { useNetwork } from '~/context/NetworkContext';
import { Tabs, TabPanel } from '~/components/ui/Tabs';
import { LoadingOverlay, Spinner } from '~/components/ui/Loading';
import { Button } from '~/components/ui/Button';
import { ConnectionForm } from './ConnectionForm';
import { ReadingCountsView } from './ReadingCountsView';
import { StalenessView } from './StalenessView';
import { ValidationRateView } from './ValidationRateView';
import { RelayerChecksView } from './RelayerChecksView';
import { OutOfRangeView } from './OutOfRangeView';
import { UptimeView } from './UptimeView';
import { LatencyView } from './LatencyView';
import { CustomerUsageView } from './CustomerUsageView';
import { TrendAnalysisView } from './TrendAnalysisView';
import { TopNListsView } from './TopNListsView';

import { BarChart3, Clock, Shield, Radio, AlertTriangle, Zap, TrendingUp, Users, LineChart, Award, RefreshCw, Activity } from 'lucide-react';

export function AnalyticsDashboard() {
  const { isConnected, isLoading, networkInfo, refreshData } = useNetwork();
  const [activeTab, setActiveTab] = useState('readings');

  if (!isConnected) {
    return <ConnectionForm />;
  }

  if (isLoading) {
    return <LoadingOverlay message="Loading sensor data..." />;
  }

  const tabs = [
    { id: 'readings', label: 'Reading Counts', icon: <BarChart3 className="w-4 h-4" /> },
    { id: 'staleness', label: 'Staleness', icon: <Clock className="w-4 h-4" /> },
    { id: 'validation', label: 'Validation Rate', icon: <Shield className="w-4 h-4" /> },
    { id: 'relayer', label: 'Relayer Checks', icon: <Radio className="w-4 h-4" /> },
    { id: 'range', label: 'Out-of-Range', icon: <AlertTriangle className="w-4 h-4" /> },
    { id: 'uptime', label: 'Device Uptime', icon: <Zap className="w-4 h-4" /> },
    { id: 'latency', label: 'Submission Latency', icon: <TrendingUp className="w-4 h-4" /> },
    { id: 'customer', label: 'Customer Usage', icon: <Users className="w-4 h-4" /> },
    { id: 'trend', label: 'Trend Analysis', icon: <LineChart className="w-4 h-4" /> },
    { id: 'topn', label: 'Top-N Lists', icon: <Award className="w-4 h-4" /> },
  ];

  return (
    <div className="min-h-screen bg-gray-50 dark:bg-gray-950">
      {/* Header */}
      <div className="bg-white dark:bg-gray-900 border-b border-gray-200 dark:border-gray-800 sticky top-0 z-40">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div className="flex items-center justify-between gap-4">
            <div className="flex items-center gap-3">
              <Activity className="w-8 h-8 text-blue-600" />
              <div>
                <h1 className="text-2xl font-bold text-gray-900 dark:text-white">IoT Network Analytics</h1>
                <p className="text-sm text-gray-500 dark:text-gray-400">
                  {networkInfo?.name} (ID: {networkInfo?.id.toString()})
                </p>
              </div>
            </div>
            <Button onClick={refreshData} variant="outline" size="sm" className="flex items-center gap-2">
              <RefreshCw className="w-4 h-4" />
              Refresh
            </Button>
          </div>
        </div>
      </div>

      {/* Navigation Tabs */}
      <div className="bg-white dark:bg-gray-900 border-b border-gray-200 dark:border-gray-800 sticky top-16 z-30 overflow-x-auto">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <Tabs tabs={tabs} activeTab={activeTab} onChange={setActiveTab} />
        </div>
      </div>

      {/* Main Content */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <TabPanel isActive={activeTab === 'readings'}>
          <ReadingCountsView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'staleness'}>
          <StalenessView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'validation'}>
          <ValidationRateView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'relayer'}>
          <RelayerChecksView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'range'}>
          <OutOfRangeView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'uptime'}>
          <UptimeView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'latency'}>
          <LatencyView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'customer'}>
          <CustomerUsageView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'trend'}>
          <TrendAnalysisView />
        </TabPanel>

        <TabPanel isActive={activeTab === 'topn'}>
          <TopNListsView />
        </TabPanel>
      </div>
    </div>
  );
}
