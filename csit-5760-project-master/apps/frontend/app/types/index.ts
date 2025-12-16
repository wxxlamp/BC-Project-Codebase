// Core types for the IoT Network Analytics SPA

export interface ReadingValue {
  timestamp: bigint;
  sequence: bigint;
  value: bigint;
  signature: string;
  fixedPoint: bigint;
  valid: boolean;
  validator: string;
}

export interface SensorInfo {
  address: string;
  id: bigint;
  owner: string;
  deviceAddress: string;
  publicKey: string;
  readingCount: bigint;
  lastSequence: bigint;
}

export interface SensorWithReadings extends SensorInfo {
  readings: ReadingValue[];
  latestReading?: ReadingValue;
}

export interface NetworkInfo {
  address: string;
  id: bigint;
  name: string;
  owner: string;
  freezed: boolean;
  sensorCount: bigint;
}

export interface ConnectionConfig {
  rpcUrl: string;
  networkAddress: string;
  fromBlock: number;
}

export type TimeWindow = '1h' | '24h' | '7d' | '30d' | 'custom';

export interface TimeRange {
  window: TimeWindow;
  startTime?: number; // Unix timestamp in seconds
  endTime?: number; // Unix timestamp in seconds
}

export interface SensorRangeConfig {
  sensorAddress: string;
  minValue: number;
  maxValue: number;
  fixedPoint: number;
}

export interface ValidationStats {
  totalReadings: number;
  validatedReadings: number;
  validReadings: number;
  invalidReadings: number;
  validationRate: number;
}

export interface RelayerStats {
  address: string;
  submissions: number;
  percentage: number;
}

export interface StalenessInfo {
  sensorAddress: string;
  sensorId: bigint;
  lastReadingTimestamp: number;
  stalenessSeconds: number;
  isStale: boolean;
}

export interface LatencyInfo {
  sensorAddress: string;
  avgLatencyMs: number;
  minLatencyMs: number;
  maxLatencyMs: number;
  latencyHistogram: { range: string; count: number }[];
}

export interface CustomerUsage {
  owner: string;
  sensorCount: number;
  totalReadings: number;
  avgReadingsPerSensor: number;
  sensors: string[];
}

export interface TrendDataPoint {
  timestamp: number;
  value: number;
  rollingAvg?: number;
  movingMedian?: number;
  isAnomaly?: boolean;
}

export interface TopNItem {
  sensorAddress: string;
  sensorId: bigint;
  value: number;
  label: string;
}

// Event types from blockchain
export interface NewReadingEvent {
  sensorAddress: string;
  timestamp: bigint;
  sequence: bigint;
  value: bigint;
  signature: string;
  blockNumber: number;
  blockTimestamp: number;
  transactionHash: string;
  submitter: string;
}

export interface ReadingValidatedEvent {
  sensorAddress: string;
  index: bigint;
  valid: boolean;
  validator: string;
  blockNumber: number;
  transactionHash: string;
}
