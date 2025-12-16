import React from 'react';
import { Database, Globe, Server, Shield, User, Smartphone, Lock, Cloud, Box, ArrowRight, CheckCircle, Terminal } from 'lucide-react';

export const SystemArchitecture = () => (
  <div className="flex flex-col items-center justify-center p-8 bg-card rounded-xl border border-gray-700">
    <h3 className="text-xl font-bold mb-8 text-secondary">System Architecture</h3>
    <div className="flex flex-col md:flex-row gap-8 items-center w-full justify-between max-w-4xl relative">
      
      {/* Client Layer */}
      <div className="flex flex-col items-center z-10">
        <div className="p-4 bg-blue-900/50 rounded-lg border border-blue-500 mb-4 shadow-[0_0_15px_rgba(59,130,246,0.5)]">
          <div className="flex gap-4">
            <div className="text-center">
              <User className="w-8 h-8 mx-auto text-blue-400" />
              <span className="text-xs mt-1 block">Creator</span>
            </div>
            <div className="text-center">
              <Smartphone className="w-8 h-8 mx-auto text-purple-400" />
              <span className="text-xs mt-1 block">Consumer</span>
            </div>
          </div>
          <p className="text-sm font-mono text-center mt-2 border-t border-blue-800 pt-2">Web3 Frontend (React)</p>
        </div>
      </div>

      <ArrowRight className="text-gray-500 hidden md:block w-8 h-8" />
      
      {/* Provider Layer */}
      <div className="flex flex-col items-center z-10">
        <div className="p-4 bg-gray-800 rounded-lg border border-gray-600 mb-4">
          <Globe className="w-10 h-10 mx-auto text-yellow-400" />
          <p className="text-sm font-mono text-center mt-2">RPC Provider</p>
          <span className="text-xs text-gray-400">(Infura/Alchemy)</span>
        </div>
      </div>

      <ArrowRight className="text-gray-500 hidden md:block w-8 h-8" />

      {/* Blockchain Layer */}
      <div className="flex flex-col items-center z-10">
        <div className="p-6 bg-indigo-900/40 rounded-lg border border-indigo-500 shadow-[0_0_20px_rgba(79,70,229,0.3)]">
          <div className="flex justify-center mb-2">
            <Box className="w-12 h-12 text-indigo-400" />
          </div>
          <h4 className="font-bold text-center mb-2">Ethereum / Polygon</h4>
          <div className="space-y-2">
            <div className="flex items-center gap-2 bg-indigo-950 p-2 rounded text-xs border border-indigo-800">
              <Shield className="w-3 h-3 text-green-400" />
              <span>Smart Contract (Solidity)</span>
            </div>
            <div className="flex items-center gap-2 bg-indigo-950 p-2 rounded text-xs border border-indigo-800">
              <Database className="w-3 h-3 text-blue-400" />
              <span>Ledger State</span>
            </div>
          </div>
        </div>
      </div>
      
      {/* Storage Sidecar */}
      <div className="absolute -bottom-24 md:bottom-auto md:-right-24 md:top-0 p-4 bg-pink-900/30 border border-pink-500/50 rounded-lg flex flex-col items-center">
         <Cloud className="w-8 h-8 text-pink-400" />
         <span className="text-xs font-mono mt-1">IPFS Storage</span>
         <span className="text-[10px] text-gray-400">Metadata & Assets</span>
      </div>
    </div>
  </div>
);

export const ClassDiagram = () => (
  <div className="p-8 bg-card rounded-xl border border-gray-700 overflow-auto">
    <h3 className="text-xl font-bold mb-8 text-secondary">UML Class Structure</h3>
    <div className="flex flex-wrap gap-8 justify-center items-start font-mono text-sm">
      
      {/* Contract Class */}
      <div className="bg-slate-900 border border-yellow-600 rounded min-w-[250px] shadow-lg">
        <div className="bg-yellow-600/20 p-2 border-b border-yellow-600 text-yellow-400 font-bold text-center">
          DRMPlatform
        </div>
        <div className="p-3 border-b border-gray-700 text-gray-300 space-y-1">
          <p>+ owner: address</p>
          <p>+ registrationFee: uint256</p>
          <p>+ copyrights: mapping(id => Work)</p>
          <p>+ balances: mapping(addr => uint)</p>
        </div>
        <div className="p-3 text-gray-400 space-y-1">
          <p>+ registerCopyright(hash): id</p>
          <p>+ setLicense(id, price, duration)</p>
          <p>+ purchaseLicense(id): bool</p>
          <p>+ withdrawEarnings()</p>
          <p>+ transferRights(id, newOwner)</p>
        </div>
      </div>

      {/* Structs */}
      <div className="flex flex-col gap-4">
        <div className="bg-slate-900 border border-blue-600 rounded min-w-[200px] shadow-lg">
          <div className="bg-blue-600/20 p-2 border-b border-blue-600 text-blue-400 font-bold text-center">
            &lt;&lt;Struct&gt;&gt; CopyrightWork
          </div>
          <div className="p-3 text-gray-300 space-y-1">
            <p>id: uint256</p>
            <p>creator: address</p>
            <p>metadataHash: string</p>
            <p>licensePrice: uint256</p>
            <p>isActive: bool</p>
          </div>
        </div>

        <div className="bg-slate-900 border border-green-600 rounded min-w-[200px] shadow-lg">
          <div className="bg-green-600/20 p-2 border-b border-green-600 text-green-400 font-bold text-center">
            &lt;&lt;Struct&gt;&gt; License
          </div>
          <div className="p-3 text-gray-300 space-y-1">
            <p>workId: uint256</p>
            <p>buyer: address</p>
            <p>expiry: uint256</p>
            <p>issuedAt: uint256</p>
          </div>
        </div>
      </div>
    </div>
  </div>
);

export const DeploymentPipeline = () => (
  <div className="bg-black rounded-xl border border-gray-800 p-4 font-mono text-sm overflow-hidden">
    <div className="flex items-center gap-2 mb-4 border-b border-gray-800 pb-2">
      <div className="w-3 h-3 rounded-full bg-red-500"></div>
      <div className="w-3 h-3 rounded-full bg-yellow-500"></div>
      <div className="w-3 h-3 rounded-full bg-green-500"></div>
      <span className="ml-2 text-gray-500">deployment-log.txt</span>
    </div>
    <div className="space-y-2 text-gray-300">
      <div className="flex">
        <span className="text-blue-500 mr-2">➜</span>
        <span>Initialize Hardhat environment...</span>
      </div>
      <div className="flex">
        <span className="text-green-500 mr-2">✔</span>
        <span>Compiling 1 Solidity file...</span>
      </div>
      <div className="flex pl-6 text-gray-500">
        - DRMPlatform.sol (0.8.19)
      </div>
      <div className="flex">
        <span className="text-blue-500 mr-2">➜</span>
        <span>Deploying to Sepolia Testnet...</span>
      </div>
      <div className="flex">
        <span className="text-purple-500 mr-2">ℹ</span>
        <span>Gas estimation: 2,450,000 units</span>
      </div>
      <div className="flex">
        <span className="text-green-500 mr-2">✔</span>
        <span className="text-yellow-300">Contract deployed at: 0x71C...9A2</span>
      </div>
      <div className="flex mt-4">
        <span className="text-blue-500 mr-2">➜</span>
        <span>Starting Verification...</span>
      </div>
      <div className="flex">
        <span className="text-green-500 mr-2">✔</span>
        <span>Verified on Etherscan. URL: https://sepolia.etherscan.io/address/0x71...</span>
      </div>
      <div className="flex mt-4 border-t border-gray-800 pt-2">
        <span className="text-blue-500 mr-2">➜</span>
        <span>Frontend Deployment (Vercel)...</span>
      </div>
      <div className="flex">
        <span className="text-green-500 mr-2">✔</span>
        <span>Build Completed (4.2s)</span>
      </div>
      <div className="flex">
        <span className="text-green-500 mr-2">✔</span>
        <span>Deployed: https://drm-platform-v1.vercel.app</span>
      </div>
    </div>
  </div>
);

export const TestResults = () => (
  <div className="bg-[#1E1E1E] rounded-xl border border-gray-700 p-6 font-mono">
    <h3 className="text-lg font-bold mb-4 flex items-center gap-2">
      <Terminal className="w-5 h-5 text-gray-400" />
      <span>Test Runner Output</span>
    </h3>
    <div className="space-y-1">
      <div className="flex justify-between text-green-400">
        <span> PASS </span>
        <span className="text-gray-400">test/DRMPlatform.test.js</span>
      </div>
      <div className="pl-4 border-l-2 border-gray-700 mt-2 space-y-1">
        <div className="flex items-center gap-2">
          <CheckCircle className="w-4 h-4 text-green-500" />
          <span className="text-gray-300">Should deploy with correct initial fee</span>
          <span className="ml-auto text-gray-500">12ms</span>
        </div>
        <div className="flex items-center gap-2">
          <CheckCircle className="w-4 h-4 text-green-500" />
          <span className="text-gray-300">Creator can register a new copyright</span>
          <span className="ml-auto text-gray-500">45ms</span>
        </div>
        <div className="flex items-center gap-2">
          <CheckCircle className="w-4 h-4 text-green-500" />
          <span className="text-gray-300">License purchase transfers ETH correctly</span>
          <span className="ml-auto text-gray-500">102ms</span>
        </div>
        <div className="flex items-center gap-2">
          <CheckCircle className="w-4 h-4 text-green-500" />
          <span className="text-gray-300">Generates unique ID for metadata hash</span>
          <span className="ml-auto text-gray-500">23ms</span>
        </div>
        <div className="flex items-center gap-2">
          <CheckCircle className="w-4 h-4 text-green-500" />
          <span className="text-gray-300">Prevents unauthorized transfers</span>
          <span className="ml-auto text-gray-500">34ms</span>
        </div>
      </div>
      
      <div className="mt-6 pt-4 border-t border-gray-700 grid grid-cols-3 gap-4 text-center">
        <div className="bg-green-900/20 p-2 rounded">
          <div className="text-2xl font-bold text-green-500">18</div>
          <div className="text-xs text-green-300">Passed</div>
        </div>
        <div className="bg-red-900/20 p-2 rounded">
          <div className="text-2xl font-bold text-red-500">0</div>
          <div className="text-xs text-red-300">Failed</div>
        </div>
        <div className="bg-blue-900/20 p-2 rounded">
          <div className="text-2xl font-bold text-blue-500">100%</div>
          <div className="text-xs text-blue-300">Coverage</div>
        </div>
      </div>
    </div>
  </div>
);
