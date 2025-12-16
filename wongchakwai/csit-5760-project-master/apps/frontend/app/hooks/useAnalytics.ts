import { useMemo } from 'react';
import { useNetwork } from '~/context/NetworkContext';
import type { TimeRange, StalenessInfo, ValidationStats, RelayerStats, CustomerUsage, TrendDataPoint, TopNItem, SensorRangeConfig } from '~/types';
import { formatValue, calculateRollingAverage, calculateMovingMedian, detectAnomalies, createHistogram } from '~/lib/utils';

// Hook to get reading counts per sensor and filtered by time
export function useReadingCounts(timeRange: TimeRange) {
  const { sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    const startTime = timeRange.startTime || 0;
    const endTime = timeRange.endTime || Math.floor(Date.now() / 1000);

    const perSensor = sensorsWithReadings.map((sensor) => {
      const filteredReadings = sensor.readings.filter((r) => {
        const ts = Number(r.timestamp);
        return ts >= startTime && ts <= endTime;
      });

      return {
        sensorAddress: sensor.address,
        sensorId: sensor.id,
        totalReadings: sensor.readings.length,
        readingsInWindow: filteredReadings.length,
        readingsPerHour: filteredReadings.length / Math.max(1, (endTime - startTime) / 3600),
      };
    });

    const globalTotal = perSensor.reduce((sum, s) => sum + s.totalReadings, 0);
    const globalInWindow = perSensor.reduce((sum, s) => sum + s.readingsInWindow, 0);

    return {
      perSensor,
      globalTotal,
      globalInWindow,
      avgReadingsPerSensor: globalTotal / Math.max(1, sensorsWithReadings.length),
    };
  }, [sensorsWithReadings, timeRange]);
}

// Hook to get staleness info
export function useStaleness(thresholdMinutes = 60) {
  const { sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    const now = Math.floor(Date.now() / 1000);
    const thresholdSeconds = thresholdMinutes * 60;

    const stalenessInfo: StalenessInfo[] = sensorsWithReadings.map((sensor) => {
      const lastReadingTimestamp = sensor.latestReading ? Number(sensor.latestReading.timestamp) : 0;
      const stalenessSeconds = lastReadingTimestamp > 0 ? now - lastReadingTimestamp : Infinity;

      return {
        sensorAddress: sensor.address,
        sensorId: sensor.id,
        lastReadingTimestamp,
        stalenessSeconds,
        isStale: stalenessSeconds > thresholdSeconds,
      };
    });

    const staleSensors = stalenessInfo.filter((s) => s.isStale);
    const freshSensors = stalenessInfo.filter((s) => !s.isStale);

    // Distribution buckets
    const distribution = [
      { label: '< 5 min', count: stalenessInfo.filter((s) => s.stalenessSeconds < 300).length },
      { label: '5-15 min', count: stalenessInfo.filter((s) => s.stalenessSeconds >= 300 && s.stalenessSeconds < 900).length },
      { label: '15-60 min', count: stalenessInfo.filter((s) => s.stalenessSeconds >= 900 && s.stalenessSeconds < 3600).length },
      { label: '1-24 hr', count: stalenessInfo.filter((s) => s.stalenessSeconds >= 3600 && s.stalenessSeconds < 86400).length },
      { label: '> 24 hr', count: stalenessInfo.filter((s) => s.stalenessSeconds >= 86400).length },
    ];

    return {
      stalenessInfo,
      staleSensors,
      freshSensors,
      distribution,
      staleCount: staleSensors.length,
      freshCount: freshSensors.length,
    };
  }, [sensorsWithReadings, thresholdMinutes]);
}

// Hook to get validation statistics
export function useValidationStats() {
  const { sensorsWithReadings, validationEvents } = useNetwork();

  return useMemo(() => {
    // Per-sensor validation stats
    const perSensor: (ValidationStats & { sensorAddress: string; sensorId: bigint })[] = sensorsWithReadings.map((sensor) => {
      const totalReadings = sensor.readings.length;
      const validatedReadings = sensor.readings.filter((r) => r.validator !== '0x0000000000000000000000000000000000000000').length;
      const validReadings = sensor.readings.filter((r) => r.valid).length;
      const invalidReadings = validatedReadings - validReadings;
      const validationRate = totalReadings > 0 ? (validatedReadings / totalReadings) * 100 : 0;

      return {
        sensorAddress: sensor.address,
        sensorId: sensor.id,
        totalReadings,
        validatedReadings,
        validReadings,
        invalidReadings,
        validationRate,
      };
    });

    // Per-validator stats
    const validatorMap = new Map<string, { validations: number; validCount: number; invalidCount: number }>();
    validationEvents.forEach((event) => {
      const existing = validatorMap.get(event.validator) || { validations: 0, validCount: 0, invalidCount: 0 };
      existing.validations++;
      if (event.valid) existing.validCount++;
      else existing.invalidCount++;
      validatorMap.set(event.validator, existing);
    });

    const perValidator = Array.from(validatorMap.entries()).map(([validator, stats]) => ({
      validator,
      ...stats,
      approvalRate: (stats.validCount / Math.max(1, stats.validations)) * 100,
    }));

    // Global stats
    const globalTotal = perSensor.reduce((sum, s) => sum + s.totalReadings, 0);
    const globalValidated = perSensor.reduce((sum, s) => sum + s.validatedReadings, 0);
    const globalValid = perSensor.reduce((sum, s) => sum + s.validReadings, 0);

    return {
      perSensor,
      perValidator,
      globalStats: {
        totalReadings: globalTotal,
        validatedReadings: globalValidated,
        validReadings: globalValid,
        invalidReadings: globalValidated - globalValid,
        validationRate: globalTotal > 0 ? (globalValidated / globalTotal) * 100 : 0,
      },
    };
  }, [sensorsWithReadings, validationEvents]);
}

// Hook to get relayer statistics
export function useRelayerStats() {
  const { readingEvents, sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    // Count submissions by address
    const submitterMap = new Map<string, { count: number; isDevice: boolean }>();
    const deviceAddresses = new Set(sensorsWithReadings.map((s) => s.deviceAddress.toLowerCase()));

    readingEvents.forEach((event) => {
      const submitter = event.submitter.toLowerCase();
      const existing = submitterMap.get(submitter) || { count: 0, isDevice: deviceAddresses.has(submitter) };
      existing.count++;
      submitterMap.set(submitter, existing);
    });

    const totalSubmissions = readingEvents.length;
    const deviceSubmissions = Array.from(submitterMap.entries())
      .filter(([_, v]) => v.isDevice)
      .reduce((sum, [_, v]) => sum + v.count, 0);
    const relayerSubmissions = totalSubmissions - deviceSubmissions;

    const relayerStats: RelayerStats[] = Array.from(submitterMap.entries())
      .filter(([_, v]) => !v.isDevice)
      .map(([address, stats]) => ({
        address,
        submissions: stats.count,
        percentage: totalSubmissions > 0 ? (stats.count / totalSubmissions) * 100 : 0,
      }))
      .sort((a, b) => b.submissions - a.submissions);

    // Detect abnormal relayer activity (more than 50% from single relayer)
    const abnormalRelayers = relayerStats.filter((r) => r.percentage > 50);

    return {
      totalSubmissions,
      deviceSubmissions,
      relayerSubmissions,
      devicePercentage: totalSubmissions > 0 ? (deviceSubmissions / totalSubmissions) * 100 : 0,
      relayerPercentage: totalSubmissions > 0 ? (relayerSubmissions / totalSubmissions) * 100 : 0,
      relayerStats,
      abnormalRelayers,
    };
  }, [readingEvents, sensorsWithReadings]);
}

// Hook to detect out-of-range readings
export function useOutOfRangeDetection(rangeConfigs: SensorRangeConfig[]) {
  const { sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    const rangeMap = new Map(rangeConfigs.map((c) => [c.sensorAddress, c]));

    const results = sensorsWithReadings.map((sensor) => {
      const config = rangeMap.get(sensor.address);
      if (!config) {
        return {
          sensorAddress: sensor.address,
          sensorId: sensor.id,
          hasConfig: false,
          outOfRangeCount: 0,
          outOfRangePercentage: 0,
          recentOutOfRange: [],
        };
      }

      const outOfRange = sensor.readings.filter((r) => {
        const value = formatValue(r.value, r.fixedPoint);
        return value < config.minValue || value > config.maxValue;
      });

      return {
        sensorAddress: sensor.address,
        sensorId: sensor.id,
        hasConfig: true,
        minValue: config.minValue,
        maxValue: config.maxValue,
        outOfRangeCount: outOfRange.length,
        outOfRangePercentage: sensor.readings.length > 0 ? (outOfRange.length / sensor.readings.length) * 100 : 0,
        recentOutOfRange: outOfRange.slice(-10).map((r) => ({
          timestamp: Number(r.timestamp),
          value: formatValue(r.value, r.fixedPoint),
        })),
      };
    });

    const totalOutOfRange = results.reduce((sum, r) => sum + r.outOfRangeCount, 0);
    const sensorsWithOutOfRange = results.filter((r) => r.outOfRangeCount > 0);

    return {
      results,
      totalOutOfRange,
      sensorsWithOutOfRange,
    };
  }, [sensorsWithReadings, rangeConfigs]);
}

// Hook to estimate device uptime
export function useDeviceUptime(expectedCadenceMinutes = 5) {
  const { sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    const cadenceSeconds = expectedCadenceMinutes * 60;

    const uptimeInfo = sensorsWithReadings.map((sensor) => {
      if (sensor.readings.length < 2) {
        return {
          sensorAddress: sensor.address,
          sensorId: sensor.id,
          uptimePercentage: sensor.readings.length > 0 ? 100 : 0,
          expectedReadings: 0,
          actualReadings: sensor.readings.length,
          gaps: [],
        };
      }

      const sortedReadings = [...sensor.readings].sort((a, b) => Number(a.timestamp) - Number(b.timestamp));

      const firstTimestamp = Number(sortedReadings[0].timestamp);
      const lastTimestamp = Number(sortedReadings[sortedReadings.length - 1].timestamp);
      const totalDuration = lastTimestamp - firstTimestamp;

      // Calculate expected readings based on cadence
      const expectedReadings = Math.floor(totalDuration / cadenceSeconds) + 1;

      // Find gaps (periods where readings are missing)
      const gaps: { start: number; end: number; duration: number }[] = [];
      for (let i = 1; i < sortedReadings.length; i++) {
        const prevTs = Number(sortedReadings[i - 1].timestamp);
        const currTs = Number(sortedReadings[i].timestamp);
        const gap = currTs - prevTs;

        if (gap > cadenceSeconds * 2) {
          // Gap is more than 2x expected cadence
          gaps.push({
            start: prevTs,
            end: currTs,
            duration: gap,
          });
        }
      }

      // Calculate uptime percentage
      const totalGapTime = gaps.reduce((sum, g) => sum + g.duration, 0);
      const uptimePercentage = totalDuration > 0 ? ((totalDuration - totalGapTime) / totalDuration) * 100 : 100;

      return {
        sensorAddress: sensor.address,
        sensorId: sensor.id,
        uptimePercentage: Math.min(100, uptimePercentage),
        expectedReadings,
        actualReadings: sensor.readings.length,
        gaps,
        firstTimestamp,
        lastTimestamp,
      };
    });

    const avgUptime = uptimeInfo.length > 0 ? uptimeInfo.reduce((sum, u) => sum + u.uptimePercentage, 0) / uptimeInfo.length : 0;

    return {
      uptimeInfo,
      avgUptime,
    };
  }, [sensorsWithReadings, expectedCadenceMinutes]);
}

// Hook to calculate submission latency
export function useSubmissionLatency() {
  const { readingEvents } = useNetwork();

  return useMemo(() => {
    // Group by sensor
    const sensorLatencies = new Map<string, number[]>();

    readingEvents.forEach((event) => {
      const readingTimestamp = Number(event.timestamp);
      const blockTimestamp = event.blockTimestamp;

      if (blockTimestamp > 0 && readingTimestamp > 0) {
        const latencyMs = (blockTimestamp - readingTimestamp) * 1000;

        const existing = sensorLatencies.get(event.sensorAddress) || [];
        existing.push(latencyMs);
        sensorLatencies.set(event.sensorAddress, existing);
      }
    });

    const perSensor = Array.from(sensorLatencies.entries()).map(([sensorAddress, latencies]) => {
      const sorted = [...latencies].sort((a, b) => a - b);
      const avg = latencies.reduce((sum, l) => sum + l, 0) / latencies.length;
      const min = sorted[0] || 0;
      const max = sorted[sorted.length - 1] || 0;
      const median = sorted[Math.floor(sorted.length / 2)] || 0;

      return {
        sensorAddress,
        avgLatencyMs: avg,
        minLatencyMs: min,
        maxLatencyMs: max,
        medianLatencyMs: median,
        histogram: createHistogram(latencies, 10),
      };
    });

    // Global histogram
    const allLatencies = Array.from(sensorLatencies.values()).flat();
    const globalHistogram = createHistogram(allLatencies, 10);
    const globalAvg = allLatencies.length > 0 ? allLatencies.reduce((sum, l) => sum + l, 0) / allLatencies.length : 0;

    return {
      perSensor,
      globalHistogram,
      globalAvgLatencyMs: globalAvg,
    };
  }, [readingEvents]);
}

// Hook to aggregate per-customer usage
export function useCustomerUsage(timeRange: TimeRange) {
  const { sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    const startTime = timeRange.startTime || 0;
    const endTime = timeRange.endTime || Math.floor(Date.now() / 1000);

    // Group sensors by owner
    const ownerMap = new Map<string, CustomerUsage>();

    sensorsWithReadings.forEach((sensor) => {
      const existing = ownerMap.get(sensor.owner) || {
        owner: sensor.owner,
        sensorCount: 0,
        totalReadings: 0,
        avgReadingsPerSensor: 0,
        sensors: [],
      };

      const readingsInWindow = sensor.readings.filter((r) => {
        const ts = Number(r.timestamp);
        return ts >= startTime && ts <= endTime;
      }).length;

      existing.sensorCount++;
      existing.totalReadings += readingsInWindow;
      existing.sensors.push(sensor.address);
      ownerMap.set(sensor.owner, existing);
    });

    // Calculate averages
    const customerUsage = Array.from(ownerMap.values()).map((c) => ({
      ...c,
      avgReadingsPerSensor: c.sensorCount > 0 ? c.totalReadings / c.sensorCount : 0,
    }));

    return customerUsage.sort((a, b) => b.totalReadings - a.totalReadings);
  }, [sensorsWithReadings, timeRange]);
}

// Hook to get trend analysis data
export function useTrendAnalysis(sensorAddress: string, windowSize = 10) {
  const { sensorsWithReadings } = useNetwork();

  return useMemo(() => {
    const sensor = sensorsWithReadings.find((s) => s.address === sensorAddress);
    if (!sensor || sensor.readings.length === 0) {
      return {
        dataPoints: [],
        hasData: false,
      };
    }

    const sortedReadings = [...sensor.readings].sort((a, b) => Number(a.timestamp) - Number(b.timestamp));

    const values = sortedReadings.map((r) => formatValue(r.value, r.fixedPoint));
    const timestamps = sortedReadings.map((r) => Number(r.timestamp));

    const rollingAvgs = calculateRollingAverage(values, windowSize);
    const movingMedians = calculateMovingMedian(values, windowSize);
    const anomalies = detectAnomalies(values);

    const dataPoints: TrendDataPoint[] = sortedReadings.map((r, i) => ({
      timestamp: timestamps[i],
      value: values[i],
      rollingAvg: rollingAvgs[i],
      movingMedian: movingMedians[i],
      isAnomaly: anomalies[i],
    }));

    return {
      dataPoints,
      hasData: true,
      sensorId: sensor.id,
    };
  }, [sensorsWithReadings, sensorAddress, windowSize]);
}

// Hook to get Top-N lists
export function useTopNLists(n = 10) {
  const { sensorsWithReadings, validationEvents, readingEvents } = useNetwork();

  return useMemo(() => {
    // Top sensors by reading count
    const byReadingCount = [...sensorsWithReadings]
      .sort((a, b) => b.readings.length - a.readings.length)
      .slice(0, n)
      .map((s) => ({
        sensorAddress: s.address,
        sensorId: s.id,
        value: s.readings.length,
        label: 'readings',
      }));

    // Top sensors by highest latest value
    const byHighestValue = [...sensorsWithReadings]
      .filter((s) => s.latestReading)
      .sort((a, b) => {
        const aVal = formatValue(a.latestReading!.value, a.latestReading!.fixedPoint);
        const bVal = formatValue(b.latestReading!.value, b.latestReading!.fixedPoint);
        return bVal - aVal;
      })
      .slice(0, n)
      .map((s) => ({
        sensorAddress: s.address,
        sensorId: s.id,
        value: formatValue(s.latestReading!.value, s.latestReading!.fixedPoint),
        label: 'latest value',
      }));

    // Bottom sensors by lowest latest value
    const byLowestValue = [...sensorsWithReadings]
      .filter((s) => s.latestReading)
      .sort((a, b) => {
        const aVal = formatValue(a.latestReading!.value, a.latestReading!.fixedPoint);
        const bVal = formatValue(b.latestReading!.value, b.latestReading!.fixedPoint);
        return aVal - bVal;
      })
      .slice(0, n)
      .map((s) => ({
        sensorAddress: s.address,
        sensorId: s.id,
        value: formatValue(s.latestReading!.value, s.latestReading!.fixedPoint),
        label: 'latest value',
      }));

    // Top validators by validation count
    const validatorCounts = new Map<string, number>();
    validationEvents.forEach((e) => {
      validatorCounts.set(e.validator, (validatorCounts.get(e.validator) || 0) + 1);
    });
    const topValidators = Array.from(validatorCounts.entries())
      .sort((a, b) => b[1] - a[1])
      .slice(0, n)
      .map(([address, count]) => ({
        sensorAddress: address,
        sensorId: BigInt(0),
        value: count,
        label: 'validations',
      }));

    // Most stale sensors
    const now = Math.floor(Date.now() / 1000);
    const byMostStale = [...sensorsWithReadings]
      .filter((s) => s.latestReading)
      .sort((a, b) => {
        const aStale = now - Number(a.latestReading!.timestamp);
        const bStale = now - Number(b.latestReading!.timestamp);
        return bStale - aStale;
      })
      .slice(0, n)
      .map((s) => ({
        sensorAddress: s.address,
        sensorId: s.id,
        value: now - Number(s.latestReading!.timestamp),
        label: 'seconds stale',
      }));

    return {
      byReadingCount,
      byHighestValue,
      byLowestValue,
      topValidators,
      byMostStale,
    };
  }, [sensorsWithReadings, validationEvents, readingEvents, n]);
}
