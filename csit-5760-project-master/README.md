# Decentralized IoT Sensor Network

This readme focuses on the usage and structure of the Decentralized IoT Sensor Network project. For project motivation, features, etc. please refer to the project report.

## Requirements

- Node.js (v20 or later)
- pnpm (v10)
- just (Optional, for task running)

## Project Structure

The project is organized into several key directories and files:

- `packages/network`: The hardhat project containing the smart contracts for the network and sensors.
- `apps/frontend`: The frontend analytics application for interacting with the sensor network.

## Demo Usage

This project includes a local deployment script for the network smart contract, which also seeds some example sensor data. To deploy the network contract locally and seed it with example data, run the following command in the terminal: (Just is used as the task runner here. You can also run the underlying scripts directly from the [justfile](./justfile) if you prefer.)

```bash
# Install all dependencies
pnpm install
# in the first terminal, start a local Hardhat node
just dev node
# in the second terminal, deploy the network contract locally and seed with example data
just dev seed
# You should see output indicating that the network contract has been deployed and that example sensor data has been transmitted.
# !Remember to mark down the network contract address displayed in the output for use in the frontend.
# e.g.: Network deployed at: 0x5FbDB2315678afecb367f032d93F642f64180aa3
# continuing in the second terminal, start the frontend to interact with the deployed contract
just dev frontend
```

After running these commands, you will have a local Hardhat node running with the network contract deployed and seeded with example sensor data. You can then interact with the contract through the frontend application.

When entering the frontend, you need the network contract address that was displayed in the output of the seed command. This address is required to configure the frontend to interact with the correct instance of the network contract.

After entering the frontend, you can use the analytics dashboard to view the seeded sensor data and verify that everything is functioning as expected. (Sometimes the frontend may take a moment to load the data, so please be patient.)

If the data does not appear immediately (Because of the delay in the blockchain), try refreshing the page using the refresh button in the top right of the analytics dashboard. This should prompt the frontend to fetch the latest data from the network contract.
