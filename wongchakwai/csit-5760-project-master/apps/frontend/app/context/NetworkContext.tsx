import { createContext, useContext, useState, useCallback, type ReactNode } from 'react';
import { JsonRpcProvider, Contract } from 'ethers';
import { NETWORK_ABI, SENSOR_ABI } from '~/lib/contracts';
import type { ConnectionConfig, NetworkInfo, SensorInfo, ReadingValue, SensorWithReadings, NewReadingEvent, ReadingValidatedEvent } from '~/types';

interface NetworkContextValue {
  // Connection state
  isConnected: boolean;
  isLoading: boolean;
  error: string | null;
  config: ConnectionConfig | null;

  // Network data
  networkInfo: NetworkInfo | null;
  sensors: SensorInfo[];
  sensorsWithReadings: SensorWithReadings[];

  // Events
  readingEvents: NewReadingEvent[];
  validationEvents: ReadingValidatedEvent[];

  // Actions
  connect: (config: ConnectionConfig) => Promise<void>;
  disconnect: () => void;
  refreshData: () => Promise<void>;
  loadSensorReadings: (sensorAddress: string, limit?: number) => Promise<ReadingValue[]>;

  // Provider
  provider: JsonRpcProvider | null;
}

const NetworkContext = createContext<NetworkContextValue | undefined>(undefined);

export function NetworkProvider({ children }: { children: ReactNode }) {
  const [isConnected, setIsConnected] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [config, setConfig] = useState<ConnectionConfig | null>(null);
  const [provider, setProvider] = useState<JsonRpcProvider | null>(null);

  const [networkInfo, setNetworkInfo] = useState<NetworkInfo | null>(null);
  const [sensors, setSensors] = useState<SensorInfo[]>([]);
  const [sensorsWithReadings, setSensorsWithReadings] = useState<SensorWithReadings[]>([]);
  const [readingEvents, setReadingEvents] = useState<NewReadingEvent[]>([]);
  const [validationEvents, setValidationEvents] = useState<ReadingValidatedEvent[]>([]);

  const loadNetworkInfo = useCallback(async (networkContract: Contract, networkAddress: string, provider: JsonRpcProvider): Promise<NetworkInfo> => {
    // Ensure there is bytecode at the address (not an EOA / empty)
    try {
      const code = await provider.getCode(networkAddress);
      if (!code || code === '0x') {
        throw new Error(`No contract deployed at network address ${networkAddress}`);
      }
    } catch (err) {
      throw new Error(`Failed to read code at network address ${networkAddress}: ${(err as Error).message}`);
    }

    const [id, name, owner, freezed, sensorCount] = await Promise.all([
      networkContract.id(),
      networkContract.name(),
      networkContract.owner(),
      networkContract.freezed(),
      networkContract.getSensorCount(),
    ]);

    return {
      address: networkAddress,
      id,
      name,
      owner,
      freezed,
      sensorCount,
    };
  }, []);

  const loadSensorInfo = useCallback(async (sensorAddress: string, provider: JsonRpcProvider): Promise<SensorInfo> => {
    const sensorContract = new Contract(sensorAddress, SENSOR_ABI, provider);

    // Verify contract exists at the sensor address
    try {
      const code = await provider.getCode(sensorAddress);
      if (!code || code === '0x') {
        throw new Error(`No contract deployed at sensor address ${sensorAddress}`);
      }
    } catch (err) {
      throw new Error(`Failed to read code at sensor address ${sensorAddress}: ${(err as Error).message}`);
    }

    const [id, owner, deviceAddress, publicKey, readingCount, lastSequence] = await Promise.all([
      sensorContract.id(),
      sensorContract.owner(),
      sensorContract.deviceAddress(),
      sensorContract.publicKey(),
      sensorContract.getReadingCount(),
      sensorContract.lastSequence(),
    ]);

    return {
      address: sensorAddress,
      id,
      owner,
      deviceAddress,
      publicKey,
      readingCount,
      lastSequence,
    };
  }, []);

  const loadSensorReadings = useCallback(
    async (sensorAddress: string, limit = 1000): Promise<ReadingValue[]> => {
      if (!provider) return [];

      const sensorContract = new Contract(sensorAddress, SENSOR_ABI, provider);
      const readingCount = await sensorContract.getReadingCount();

      const readings: ReadingValue[] = [];
      const count = Math.min(Number(readingCount), limit);

      // Batch fetch readings
      const batchSize = 100;
      for (let i = 0; i < count; i += batchSize) {
        const promises = [];
        for (let j = i; j < Math.min(i + batchSize, count); j++) {
          promises.push(sensorContract.getReading(j));
        }
        const batch = await Promise.all(promises);
        readings.push(
          ...batch.map((r: any) => ({
            timestamp: r.timestamp,
            sequence: r.sequence,
            value: r.value,
            signature: r.signature,
            fixedPoint: r.fixedPoint,
            valid: r.valid,
            validator: r.validator,
          }))
        );
      }

      return readings;
    },
    [provider]
  );

  const loadEvents = useCallback(async (provider: JsonRpcProvider, sensorAddresses: string[], fromBlock: number) => {
    const newReadingEvents: NewReadingEvent[] = [];
    const validationEvents: ReadingValidatedEvent[] = [];

    // Load events for each sensor
    for (const sensorAddress of sensorAddresses) {
      const sensorContract = new Contract(sensorAddress, SENSOR_ABI, provider);

      try {
        // Get NewReading events
        const readingFilter = sensorContract.filters.NewReading();
        const readingLogs = await sensorContract.queryFilter(readingFilter, fromBlock);

        for (const log of readingLogs) {
          const block = await log.getBlock();
          const tx = await log.getTransaction();
          const parsed = sensorContract.interface.parseLog({
            topics: log.topics as string[],
            data: log.data,
          });

          if (parsed) {
            newReadingEvents.push({
              sensorAddress,
              timestamp: parsed.args[0],
              sequence: parsed.args[1],
              value: parsed.args[2],
              signature: parsed.args[3],
              blockNumber: log.blockNumber,
              blockTimestamp: block?.timestamp || 0,
              transactionHash: log.transactionHash,
              submitter: tx?.from || '',
            });
          }
        }

        // Get ReadingValidated events
        const validationFilter = sensorContract.filters.ReadingValidated();
        const validationLogs = await sensorContract.queryFilter(validationFilter, fromBlock);

        for (const log of validationLogs) {
          const parsed = sensorContract.interface.parseLog({
            topics: log.topics as string[],
            data: log.data,
          });

          if (parsed) {
            validationEvents.push({
              sensorAddress,
              index: parsed.args[0],
              valid: parsed.args[1],
              validator: parsed.args[2],
              blockNumber: log.blockNumber,
              transactionHash: log.transactionHash,
            });
          }
        }
      } catch (err) {
        console.error(`Error loading events for sensor ${sensorAddress}:`, err);
      }
    }

    return { newReadingEvents, validationEvents };
  }, []);

  const connect = useCallback(
    async (connectionConfig: ConnectionConfig) => {
      setIsLoading(true);
      setError(null);

      try {
        const newProvider = new JsonRpcProvider(connectionConfig.rpcUrl);

        // Test connection
        await newProvider.getBlockNumber();

        // Load network info
        const networkContract = new Contract(connectionConfig.networkAddress, NETWORK_ABI, newProvider);

        const info = await loadNetworkInfo(networkContract, connectionConfig.networkAddress, newProvider);

        // Load sensor addresses
        const sensorAddresses: string[] = await networkContract.getSensors();

        // Load sensor info for each sensor
        const sensorInfoPromises = sensorAddresses.map((addr) => loadSensorInfo(addr, newProvider));
        const sensorInfos = await Promise.all(sensorInfoPromises);

        // Load events
        const { newReadingEvents, validationEvents: valEvents } = await loadEvents(newProvider, sensorAddresses, connectionConfig.fromBlock);

        // Load readings for each sensor and create sensorsWithReadings
        const sensorsWithReadingsData: SensorWithReadings[] = [];
        for (const sensor of sensorInfos) {
          const readings = await loadSensorReadings(sensor.address, 1000);
          sensorsWithReadingsData.push({
            ...sensor,
            readings,
            latestReading: readings.length > 0 ? readings[readings.length - 1] : undefined,
          });
        }

        setProvider(newProvider);
        setConfig(connectionConfig);
        setNetworkInfo(info);
        setSensors(sensorInfos);
        setSensorsWithReadings(sensorsWithReadingsData);
        setReadingEvents(newReadingEvents);
        setValidationEvents(valEvents);
        setIsConnected(true);
      } catch (err: any) {
        setError(err.message || 'Failed to connect');
        setIsConnected(false);
      } finally {
        setIsLoading(false);
      }
    },
    [loadNetworkInfo, loadSensorInfo, loadSensorReadings, loadEvents]
  );

  const disconnect = useCallback(() => {
    setIsConnected(false);
    setProvider(null);
    setConfig(null);
    setNetworkInfo(null);
    setSensors([]);
    setSensorsWithReadings([]);
    setReadingEvents([]);
    setValidationEvents([]);
    setError(null);
  }, []);

  const refreshData = useCallback(async () => {
    if (!config || !provider) return;

    setIsLoading(true);
    setError(null);

    try {
      const networkContract = new Contract(config.networkAddress, NETWORK_ABI, provider);
      const info = await loadNetworkInfo(networkContract, config.networkAddress, provider);

      const sensorAddresses: string[] = await networkContract.getSensors();
      const sensorInfoPromises = sensorAddresses.map((addr) => loadSensorInfo(addr, provider));
      const sensorInfos = await Promise.all(sensorInfoPromises);

      const { newReadingEvents, validationEvents: valEvents } = await loadEvents(provider, sensorAddresses, config.fromBlock);

      const sensorsWithReadingsData: SensorWithReadings[] = [];
      for (const sensor of sensorInfos) {
        const readings = await loadSensorReadings(sensor.address, 1000);
        sensorsWithReadingsData.push({
          ...sensor,
          readings,
          latestReading: readings.length > 0 ? readings[readings.length - 1] : undefined,
        });
      }

      setNetworkInfo(info);
      setSensors(sensorInfos);
      setSensorsWithReadings(sensorsWithReadingsData);
      setReadingEvents(newReadingEvents);
      setValidationEvents(valEvents);
    } catch (err: any) {
      setError(err.message || 'Failed to refresh data');
    } finally {
      setIsLoading(false);
    }
  }, [config, provider, loadNetworkInfo, loadSensorInfo, loadSensorReadings, loadEvents]);

  const value: NetworkContextValue = {
    isConnected,
    isLoading,
    error,
    config,
    networkInfo,
    sensors,
    sensorsWithReadings,
    readingEvents,
    validationEvents,
    connect,
    disconnect,
    refreshData,
    loadSensorReadings,
    provider,
  };

  return <NetworkContext.Provider value={value}>{children}</NetworkContext.Provider>;
}

export function useNetwork() {
  const context = useContext(NetworkContext);
  if (context === undefined) {
    throw new Error('useNetwork must be used within a NetworkProvider');
  }
  return context;
}
