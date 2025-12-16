import { useState } from 'react';
import { Card } from '~/components/ui/Card';
import { Button } from '~/components/ui/Button';
import { Input, Select } from '~/components/ui/Input';
import { useNetwork } from '~/context/NetworkContext';
import { Wifi, Database, RefreshCw } from 'lucide-react';

interface ConnectionFormProps {
  onConnect?: () => void;
}

export function ConnectionForm({ onConnect }: ConnectionFormProps) {
  const { connect, isLoading, error, isConnected, networkInfo, disconnect } = useNetwork();

  const [rpcUrl, setRpcUrl] = useState('http://localhost:8545');
  const [networkAddress, setNetworkAddress] = useState('');
  const [fromBlock, setFromBlock] = useState('0');

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    await connect({
      rpcUrl,
      networkAddress,
      fromBlock: parseInt(fromBlock) || 0,
    });
    onConnect?.();
  };

  if (isConnected && networkInfo) {
    return (
      <Card className="max-w-2xl mx-auto">
        <div className="text-center">
          <div className="mx-auto w-12 h-12 bg-green-100 dark:bg-green-900/30 rounded-full flex items-center justify-center mb-4">
            <Wifi className="w-6 h-6 text-green-600 dark:text-green-400" />
          </div>
          <h2 className="text-xl font-semibold text-gray-900 dark:text-white mb-2">Connected to Network</h2>
          <p className="text-gray-600 dark:text-gray-400 mb-6">
            {networkInfo.name} (ID: {networkInfo.id.toString()})
          </p>

          <div className="bg-gray-50 dark:bg-gray-800/50 rounded-lg p-4 mb-6 text-left">
            <div className="grid grid-cols-2 gap-4 text-sm">
              <div>
                <span className="text-gray-500 dark:text-gray-400">Network Address</span>
                <p className="font-mono text-gray-900 dark:text-white truncate">{networkInfo.address}</p>
              </div>
              <div>
                <span className="text-gray-500 dark:text-gray-400">Owner</span>
                <p className="font-mono text-gray-900 dark:text-white truncate">{networkInfo.owner}</p>
              </div>
              <div>
                <span className="text-gray-500 dark:text-gray-400">Sensors</span>
                <p className="text-gray-900 dark:text-white">{networkInfo.sensorCount.toString()}</p>
              </div>
              <div>
                <span className="text-gray-500 dark:text-gray-400">Status</span>
                <p className={networkInfo.freezed ? 'text-red-600' : 'text-green-600'}>{networkInfo.freezed ? 'Frozen' : 'Active'}</p>
              </div>
            </div>
          </div>

          <Button variant="outline" onClick={disconnect}>
            Disconnect
          </Button>
        </div>
      </Card>
    );
  }

  return (
    <Card className="max-w-2xl mx-auto">
      <div className="text-center mb-8">
        <div className="mx-auto w-12 h-12 bg-blue-100 dark:bg-blue-900/30 rounded-full flex items-center justify-center mb-4">
          <Database className="w-6 h-6 text-blue-600 dark:text-blue-400" />
        </div>
        <h2 className="text-xl font-semibold text-gray-900 dark:text-white mb-2">Connect to Network</h2>
        <p className="text-gray-600 dark:text-gray-400">Enter your RPC endpoint and Network contract address to start analyzing sensor data</p>
      </div>

      <form onSubmit={handleSubmit} className="space-y-4">
        <Input
          label="RPC URL"
          value={rpcUrl}
          onChange={(e) => setRpcUrl(e.target.value)}
          placeholder="http://localhost:8545"
          helperText="The JSON-RPC endpoint of your Ethereum node"
        />

        <Input
          label="Network Contract Address"
          value={networkAddress}
          onChange={(e) => setNetworkAddress(e.target.value)}
          placeholder="0x..."
          helperText="The address of the deployed Network contract"
        />

        <Input
          label="From Block"
          type="number"
          value={fromBlock}
          onChange={(e) => setFromBlock(e.target.value)}
          placeholder="0"
          helperText="Start block for event indexing (use 0 for genesis)"
        />

        {error && (
          <div className="p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg">
            <p className="text-sm text-red-600 dark:text-red-400">{error}</p>
          </div>
        )}

        <Button type="submit" isLoading={isLoading} className="w-full">
          {isLoading ? 'Connecting...' : 'Connect'}
        </Button>
      </form>

      <div className="mt-6 pt-6 border-t border-gray-200 dark:border-gray-700">
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center">
          You can also pass the connection config via URL query parameters:
          <code className="block mt-2 text-xs bg-gray-100 dark:bg-gray-800 px-2 py-1 rounded">?rpc=http://...&address=0x...&fromBlock=0</code>
        </p>
      </div>
    </Card>
  );
}
