import type { HardhatUserConfig } from 'hardhat/config';

import hardhatToolboxMochaEthersPlugin from '@nomicfoundation/hardhat-toolbox-mocha-ethers';
import { configVariable } from 'hardhat/config';
import { EdrNetworkAccountUserConfig } from 'hardhat/types/config';
import crypto from 'crypto';
import fs from 'fs';
import path from 'path';

const __dirname = path.resolve();

const NUM_ACCOUNTS = 20;
const KEY_LENGTH_BYTES = 32;

// Helper to format balance in wei as decimal string using BigInt
function toEth(n: number): string {
  const bn = BigInt(Math.floor(n));
  const wei = bn * 10n ** 18n;
  return wei.toString();
}

// Generate a 32-byte Ethereum private key as hex string with 0x prefix
function generatePrivateKey(): string {
  const buf = crypto.randomBytes(KEY_LENGTH_BYTES);
  return '0x' + buf.toString('hex');
}

// Persist generated accounts to a JSON file so keys can be retrieved later
function persistGeneratedAccounts(accounts: Array<EdrNetworkAccountUserConfig>) {
  try {
    const outPath = path.resolve(__dirname, 'generated-accounts.json');
    fs.writeFileSync(outPath, JSON.stringify(accounts, null, 2), { encoding: 'utf8' });
    console.log(`Wrote generated accounts to ${outPath}`);
  } catch (e) {
    console.error('Failed to write generated accounts:', e);
  }
}

function generateAccount(): EdrNetworkAccountUserConfig[] {
  const outPath = path.resolve(__dirname, 'generated-accounts.json');
  if (fs.existsSync(outPath)) {
    console.log(`Using existing generated accounts from ${outPath}`);
    const data = fs.readFileSync(outPath, { encoding: 'utf8' });
    const accounts = JSON.parse(data) as Array<EdrNetworkAccountUserConfig>;
    if (accounts.length !== NUM_ACCOUNTS) {
      console.warn(`Warning: expected ${NUM_ACCOUNTS} accounts but found ${accounts.length}`);
    }
    return accounts;
  }
  console.log(`No existing generated accounts found, creating ${NUM_ACCOUNTS} new accounts`);

  const accounts = Array.from({ length: NUM_ACCOUNTS }).map(() => {
    const privateKey = generatePrivateKey();
    const account: EdrNetworkAccountUserConfig = {
      privateKey,
      balance: toEth(10000),
    };
    return account;
  });
  // Persist immediately so the key is available after startup
  persistGeneratedAccounts(accounts);
  return accounts;
}

const config: HardhatUserConfig = {
  plugins: [hardhatToolboxMochaEthersPlugin],
  solidity: {
    profiles: {
      default: {
        version: '0.8.28',
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
        },
      },
      production: {
        version: '0.8.28',
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
        },
      },
    },
  },
  networks: {
    hardhatMainnet: {
      type: 'edr-simulated',
      chainType: 'l1',
      accounts: generateAccount(),
    },
    hardhatOp: {
      type: 'edr-simulated',
      chainType: 'op',
    },
    sepolia: {
      type: 'http',
      chainType: 'l1',
      url: configVariable('SEPOLIA_RPC_URL'),
      accounts: [configVariable('SEPOLIA_PRIVATE_KEY')],
    },
  },
};

export default config;
