import { buildModule } from '@nomicfoundation/hardhat-ignition/modules';

export default buildModule('IOTNetwork', (m) => {
  const network = m.contract('Network');
  const sensor = m.contract('Sensor');

  return { network, sensor };
});
