import React, { useState, useEffect } from 'react';
import { 
  LayoutDashboard, 
  Store, 
  FilePlus, 
  BookOpen, 
  Wallet, 
  Search, 
  ShieldCheck, 
  Copyright,
  BarChart3,
  Globe,
  Loader2,
  FileText,
  Music,
  Image as ImageIcon,
  Video,
  Code2,
  Copy
} from 'lucide-react';
import { ResponsiveContainer, BarChart, Bar, XAxis, YAxis, Tooltip, CartesianGrid } from 'recharts';
import { SystemArchitecture, ClassDiagram, DeploymentPipeline, TestResults } from './components/Diagrams';
import { generateMetadata } from './services/Service.ts';
import { CopyrightWork, License, Transaction, UserState, UserRole } from './types';

// --- MOCK DATA ---
const MOCK_ASSETS: CopyrightWork[] = [
  {
    id: '1',
    title: 'Neon Cyberpunk City',
    description: 'A high-resolution digital painting of a futuristic Tokyo.',
    owner: '0x123...abc',
    metadataHash: 'QmHash123',
    type: 'Image',
    licensePrice: 0.05,
    licenseDuration: 365,
    imageUrl: 'https://picsum.photos/seed/cyberpunk/400/300',
    timestamp: Date.now() - 1000000
  },
  {
    id: '2',
    title: 'Deep Focus Beats',
    description: 'Lo-fi hip hop track for studying and coding.',
    owner: '0x456...def',
    metadataHash: 'QmHash456',
    type: 'Music',
    licensePrice: 0.02,
    licenseDuration: 30,
    imageUrl: 'https://picsum.photos/seed/music/400/300',
    timestamp: Date.now() - 500000
  },
  {
    id: '3',
    title: 'Smart Contract Audit Report',
    description: 'Comprehensive security analysis of ERC-20 tokens.',
    owner: '0x789...ghi',
    metadataHash: 'QmHash789',
    type: 'Text',
    licensePrice: 0.1,
    licenseDuration: 9999,
    imageUrl: 'https://picsum.photos/seed/doc/400/300',
    timestamp: Date.now() - 200000
  }
];

// --- SOLIDITY CODE STRING ---
const SOLIDITY_CODE = `// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

contract DRMPlatform {
    struct CopyrightWork {
        uint256 id;
        address owner;
        string metadataHash;
        uint256 licensePrice;
        uint256 licenseDuration;
        bool isRegistered;
    }

    uint256 public registrationFee;
    address public admin;
    uint256 private _currentId;

    mapping(uint256 => CopyrightWork) public copyrights;
    mapping(address => uint256) public earnings;

    event CopyrightRegistered(uint256 indexed id, address indexed owner, string metadataHash);
    event LicensePurchased(uint256 indexed id, address indexed buyer, uint256 pricePaid);

    constructor(uint256 initialFee) {
        registrationFee = initialFee;
        admin = msg.sender;
    }

    function registerCopyright(string memory metadataHash) public payable returns (uint256) {
        require(msg.value >= registrationFee, "Insufficient registration fee");
        _currentId++;
        copyrights[_currentId] = CopyrightWork({
            id: _currentId,
            owner: msg.sender,
            metadataHash: metadataHash,
            licensePrice: 0,
            licenseDuration: 0,
            isRegistered: true
        });
        earnings[admin] += msg.value;
        emit CopyrightRegistered(_currentId, msg.sender, metadataHash);
        return _currentId;
    }

    function setLicense(uint256 copyrightId, uint256 price, uint256 duration) public {
        require(copyrights[copyrightId].owner == msg.sender, "Only owner");
        copyrights[copyrightId].licensePrice = price;
        copyrights[copyrightId].licenseDuration = duration;
    }

    function purchaseLicense(uint256 copyrightId) public payable {
        CopyrightWork memory work = copyrights[copyrightId];
        require(work.isRegistered, "Not found");
        require(msg.value >= work.licensePrice, "Insufficient payment");
        earnings[work.owner] += msg.value;
        emit LicensePurchased(copyrightId, msg.sender, msg.value);
    }

    function getCopyrightInfo(uint256 copyrightId) public view returns (address, string memory, uint256, uint256) {
        CopyrightWork memory w = copyrights[copyrightId];
        return (w.owner, w.metadataHash, w.licensePrice, w.licenseDuration);
    }
}`;

// --- APP COMPONENT ---

export default function App() {
  const [activeTab, setActiveTab] = useState<'market' | 'register' | 'dashboard' | 'docs'>('market');
  const [user, setUser] = useState<UserState>({
    address: '0xYour...Wallet',
    balance: 10.5,
    role: UserRole.CREATOR,
    ownedWorks: [],
    purchasedLicenses: []
  });
  const [assets, setAssets] = useState<CopyrightWork[]>(MOCK_ASSETS);
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [isProcessing, setIsProcessing] = useState(false);

  // Registration Form State
  const [regForm, setRegForm] = useState({ title: '', type: 'Image', price: '', duration: '' });
  const [aiMetadata, setAiMetadata] = useState<string | null>(null);
  const [isGeneratingAI, setIsGeneratingAI] = useState(false);

  // --- ACTIONS ---

  const handleRegister = async () => {
    setIsProcessing(true);
    // Simulate Blockchain delay
    setTimeout(() => {
      const newWork: CopyrightWork = {
        id: Math.random().toString(36).substr(2, 9),
        title: regForm.title,
        description: aiMetadata ? JSON.parse(aiMetadata).description : 'User generated content',
        owner: user.address,
        metadataHash: `Qm${Math.random().toString(36).substr(2, 16)}`,
        type: regForm.type as any,
        licensePrice: parseFloat(regForm.price) || 0,
        licenseDuration: parseInt(regForm.duration) || 365,
        imageUrl: `https://picsum.photos/seed/${regForm.title}/400/300`,
        timestamp: Date.now()
      };

      setAssets([newWork, ...assets]);
      setUser({ ...user, ownedWorks: [...user.ownedWorks, newWork.id] });
      setTransactions([
        {
          hash: `0x${Math.random().toString(16).substr(2, 40)}`,
          from: user.address,
          to: 'Contract',
          amount: 0.001, // Gas/Fee
          type: 'Registration',
          timestamp: Date.now()
        },
        ...transactions
      ]);
      setIsProcessing(false);
      setActiveTab('dashboard');
      setRegForm({ title: '', type: 'Image', price: '', duration: '' });
      setAiMetadata(null);
    }, 1500);
  };

  const handlePurchase = (work: CopyrightWork) => {
    if (user.balance < work.licensePrice) {
      alert("Insufficient funds!");
      return;
    }
    setIsProcessing(true);
    setTimeout(() => {
      setUser({ 
        ...user, 
        balance: user.balance - work.licensePrice,
        purchasedLicenses: [...user.purchasedLicenses, work.id]
      });
      setTransactions([
        {
          hash: `0x${Math.random().toString(16).substr(2, 40)}`,
          from: user.address,
          to: work.owner,
          amount: work.licensePrice,
          type: 'Purchase',
          timestamp: Date.now()
        },
        ...transactions
      ]);
      setIsProcessing(false);
      alert(`License purchased for ${work.title}!`);
    }, 1500);
  };

  const generateAIMetadata = async () => {
    if (!regForm.title) return;
    setIsGeneratingAI(true);
    const result = await generateMetadata(regForm.title, regForm.type);
    setAiMetadata(result);
    setIsGeneratingAI(false);
  };

  const copyCode = () => {
    navigator.clipboard.writeText(SOLIDITY_CODE);
    alert('Smart contract code copied to clipboard!');
  };

  // --- RENDERERS ---

  const renderIcon = (type: string) => {
    switch (type) {
      case 'Music': return <Music className="w-5 h-5" />;
      case 'Video': return <Video className="w-5 h-5" />;
      case 'Text': return <FileText className="w-5 h-5" />;
      default: return <ImageIcon className="w-5 h-5" />;
    }
  };

  return (
    <div className="flex h-screen bg-dark text-gray-100 overflow-hidden font-sans">
      
      {/* SIDEBAR */}
      <aside className="w-64 bg-card border-r border-gray-700 flex flex-col hidden md:flex">
        <div className="p-6 border-b border-gray-700">
          <div className="flex items-center gap-2 text-primary">
            <ShieldCheck className="w-8 h-8" />
            <h1 className="text-xl font-bold tracking-tight text-white">D-DRM</h1>
          </div>
          <p className="text-xs text-gray-500 mt-2">Decentralized Rights Mgmt</p>
        </div>

        <nav className="flex-1 p-4 space-y-2">
          <button 
            onClick={() => setActiveTab('market')}
            className={`w-full flex items-center gap-3 px-4 py-3 rounded-lg transition-colors ${activeTab === 'market' ? 'bg-primary text-white' : 'hover:bg-gray-700 text-gray-400'}`}
          >
            <Store className="w-5 h-5" />
            Marketplace
          </button>
          <button 
            onClick={() => setActiveTab('register')}
            className={`w-full flex items-center gap-3 px-4 py-3 rounded-lg transition-colors ${activeTab === 'register' ? 'bg-primary text-white' : 'hover:bg-gray-700 text-gray-400'}`}
          >
            <FilePlus className="w-5 h-5" />
            Register Copyright
          </button>
          <button 
            onClick={() => setActiveTab('dashboard')}
            className={`w-full flex items-center gap-3 px-4 py-3 rounded-lg transition-colors ${activeTab === 'dashboard' ? 'bg-primary text-white' : 'hover:bg-gray-700 text-gray-400'}`}
          >
            <LayoutDashboard className="w-5 h-5" />
            My Dashboard
          </button>
          <button 
            onClick={() => setActiveTab('docs')}
            className={`w-full flex items-center gap-3 px-4 py-3 rounded-lg transition-colors ${activeTab === 'docs' ? 'bg-primary text-white' : 'hover:bg-gray-700 text-gray-400'}`}
          >
            <BookOpen className="w-5 h-5" />
            System Design
          </button>
        </nav>

        <div className="p-4 border-t border-gray-700 bg-gray-900/50">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-full bg-gradient-to-tr from-primary to-purple-500 flex items-center justify-center font-bold">
              U
            </div>
            <div className="flex-1 overflow-hidden">
              <p className="text-sm font-medium truncate">{user.address}</p>
              <p className="text-xs text-secondary flex items-center gap-1">
                <span className="w-2 h-2 rounded-full bg-secondary animate-pulse"></span>
                {user.balance.toFixed(4)} ETH
              </p>
            </div>
          </div>
        </div>
      </aside>

      {/* MOBILE NAV (Bottom) */}
      <div className="md:hidden fixed bottom-0 left-0 right-0 bg-card border-t border-gray-700 flex justify-around p-3 z-50">
         <button onClick={() => setActiveTab('market')} className={`p-2 rounded ${activeTab === 'market' ? 'text-primary' : 'text-gray-400'}`}><Store/></button>
         <button onClick={() => setActiveTab('register')} className={`p-2 rounded ${activeTab === 'register' ? 'text-primary' : 'text-gray-400'}`}><FilePlus/></button>
         <button onClick={() => setActiveTab('dashboard')} className={`p-2 rounded ${activeTab === 'dashboard' ? 'text-primary' : 'text-gray-400'}`}><LayoutDashboard/></button>
      </div>

      {/* MAIN CONTENT */}
      <main className="flex-1 overflow-y-auto bg-dark pb-20 md:pb-0">
        <header className="sticky top-0 z-40 bg-dark/80 backdrop-blur-md border-b border-gray-800 p-6 flex justify-between items-center">
          <div>
            <h2 className="text-2xl font-bold text-white capitalize">{activeTab === 'docs' ? 'System Documentation' : activeTab}</h2>
            <p className="text-sm text-gray-400">
              {activeTab === 'market' && 'Browse and license digital assets.'}
              {activeTab === 'register' && 'Secure your intellectual property on-chain.'}
              {activeTab === 'dashboard' && 'Manage your assets and earnings.'}
              {activeTab === 'docs' && 'Architecture, UML, and Testing Reports.'}
            </p>
          </div>
          <div className="hidden md:flex items-center gap-4">
             <div className="relative">
               <Search className="absolute left-3 top-2.5 w-4 h-4 text-gray-500" />
               <input type="text" placeholder="Search hash or title..." className="bg-gray-800 border border-gray-700 rounded-full pl-10 pr-4 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-primary w-64" />
             </div>
             <button className="bg-gray-800 hover:bg-gray-700 text-white p-2 rounded-full border border-gray-700 transition">
               <Globe className="w-5 h-5" />
             </button>
          </div>
        </header>

        <div className="p-6 max-w-7xl mx-auto">
          
          {/* --- MARKETPLACE TAB --- */}
          {activeTab === 'market' && (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
              {assets.map((asset) => (
                <div key={asset.id} className="bg-card rounded-xl border border-gray-700 overflow-hidden hover:border-primary transition group shadow-lg">
                  <div className="h-48 bg-gray-800 relative overflow-hidden">
                    <img src={asset.imageUrl} alt={asset.title} className="w-full h-full object-cover group-hover:scale-105 transition duration-500" />
                    <div className="absolute top-3 right-3 bg-black/60 backdrop-blur px-2 py-1 rounded text-xs font-mono text-white flex items-center gap-1 border border-white/10">
                      {renderIcon(asset.type)} {asset.type}
                    </div>
                  </div>
                  <div className="p-5">
                    <div className="flex justify-between items-start mb-2">
                      <h3 className="font-bold text-lg text-white line-clamp-1">{asset.title}</h3>
                    </div>
                    <p className="text-gray-400 text-sm mb-4 line-clamp-2 h-10">{asset.description}</p>
                    
                    <div className="flex items-center justify-between text-sm text-gray-500 mb-4 bg-gray-800/50 p-2 rounded">
                      <span>Price</span>
                      <span className="font-mono text-white">{asset.licensePrice} ETH</span>
                    </div>

                    <button 
                      onClick={() => handlePurchase(asset)}
                      disabled={isProcessing}
                      className="w-full bg-primary hover:bg-indigo-500 text-white font-medium py-2 rounded-lg transition active:scale-95 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center gap-2"
                    >
                      {isProcessing ? <Loader2 className="animate-spin w-4 h-4"/> : <Wallet className="w-4 h-4" />}
                      Purchase License
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}

          {/* --- REGISTER TAB --- */}
          {activeTab === 'register' && (
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
              <div className="bg-card p-8 rounded-xl border border-gray-700 shadow-xl">
                <h3 className="text-xl font-bold mb-6 flex items-center gap-2">
                  <Copyright className="text-secondary" />
                  New Registration
                </h3>
                
                <div className="space-y-6">
                  <div>
                    <label className="block text-sm font-medium text-gray-400 mb-2">Asset Type</label>
                    <div className="grid grid-cols-4 gap-2">
                      {['Image', 'Music', 'Text', 'Video'].map(type => (
                        <button
                          key={type}
                          onClick={() => setRegForm({...regForm, type})}
                          className={`p-3 rounded-lg border flex flex-col items-center gap-2 text-xs transition ${regForm.type === type ? 'bg-primary/20 border-primary text-primary' : 'bg-gray-800 border-gray-700 text-gray-400 hover:bg-gray-700'}`}
                        >
                          {renderIcon(type)}
                          {type}
                        </button>
                      ))}
                    </div>
                  </div>

                  <div>
                    <label className="block text-sm font-medium text-gray-400 mb-2">Title</label>
                    <input 
                      type="text" 
                      value={regForm.title}
                      onChange={(e) => setRegForm({...regForm, title: e.target.value})}
                      className="w-full bg-gray-900 border border-gray-700 rounded-lg p-3 text-white focus:ring-2 focus:ring-primary outline-none"
                      placeholder="e.g., Summer Vibes 2024"
                    />
                  </div>

                  <div>
                    <label className="block text-sm font-medium text-gray-400 mb-2">Upload File</label>
                    <div className="border-2 border-dashed border-gray-700 rounded-lg p-8 flex flex-col items-center justify-center text-gray-500 hover:border-gray-500 transition cursor-pointer bg-gray-900/50">
                      <FilePlus className="w-10 h-10 mb-2 opacity-50" />
                      <p className="text-xs">Drag and drop or click to upload</p>
                    </div>
                  </div>

                  <div className="grid grid-cols-2 gap-4">
                    <div>
                      <label className="block text-sm font-medium text-gray-400 mb-2">License Price (ETH)</label>
                      <input 
                        type="number" 
                        value={regForm.price}
                        onChange={(e) => setRegForm({...regForm, price: e.target.value})}
                        className="w-full bg-gray-900 border border-gray-700 rounded-lg p-3 text-white focus:ring-2 focus:ring-primary outline-none"
                        placeholder="0.05"
                      />
                    </div>
                    <div>
                      <label className="block text-sm font-medium text-gray-400 mb-2">Duration (Days)</label>
                      <input 
                        type="number" 
                        value={regForm.duration}
                        onChange={(e) => setRegForm({...regForm, duration: e.target.value})}
                        className="w-full bg-gray-900 border border-gray-700 rounded-lg p-3 text-white focus:ring-2 focus:ring-primary outline-none"
                        placeholder="365"
                      />
                    </div>
                  </div>

                  <button 
                    onClick={handleRegister}
                    disabled={isProcessing || !regForm.title}
                    className="w-full bg-secondary hover:bg-emerald-600 text-white font-bold py-4 rounded-lg shadow-lg shadow-emerald-900/20 transition active:scale-95 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center gap-2"
                  >
                    {isProcessing ? <Loader2 className="animate-spin" /> : <ShieldCheck />}
                    Mint Copyright Certificate
                  </button>
                </div>
              </div>

              {/* AI ASSISTANT PANEL */}
              <div className="bg-gradient-to-br from-indigo-900/50 to-purple-900/20 border border-indigo-500/30 p-8 rounded-xl">
                <div className="flex items-center gap-2 mb-4">
                  <div className="w-2 h-2 rounded-full bg-indigo-400 animate-pulse"></div>
                  <h3 className="font-bold text-indigo-100">AI Legal Assistant (Gemini)</h3>
                </div>
                <p className="text-sm text-indigo-300 mb-6">
                  Automatically generate metadata descriptions and keywords to enhance discoverability and legal clarity for your asset.
                </p>
                
                <button 
                   onClick={generateAIMetadata}
                   disabled={isGeneratingAI || !regForm.title}
                   className="mb-6 w-full py-2 bg-indigo-600/50 hover:bg-indigo-600 border border-indigo-500 text-indigo-100 rounded transition text-sm flex items-center justify-center gap-2"
                >
                  {isGeneratingAI ? <Loader2 className="animate-spin w-3 h-3"/> : "Generate Metadata"}
                </button>

                {aiMetadata && (
                  <div className="bg-black/40 p-4 rounded-lg border border-indigo-500/30 text-xs font-mono text-indigo-200">
                    <pre className="whitespace-pre-wrap">{JSON.stringify(JSON.parse(aiMetadata), null, 2)}</pre>
                  </div>
                )}

                {!aiMetadata && (
                   <div className="border border-dashed border-indigo-500/30 rounded h-48 flex items-center justify-center text-indigo-500/50 text-xs font-mono">
                     Waiting for input...
                   </div>
                )}
              </div>
            </div>
          )}

          {/* --- DASHBOARD TAB --- */}
          {activeTab === 'dashboard' && (
             <div className="space-y-8">
                {/* Stats Row */}
                <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
                  <div className="bg-card p-6 rounded-xl border border-gray-700">
                    <p className="text-gray-400 text-xs uppercase font-bold">Total Earnings</p>
                    <p className="text-2xl font-bold text-white mt-1">2.45 ETH</p>
                    <p className="text-xs text-green-500 mt-2 flex items-center gap-1">▲ 12% this week</p>
                  </div>
                  <div className="bg-card p-6 rounded-xl border border-gray-700">
                    <p className="text-gray-400 text-xs uppercase font-bold">Assets Owned</p>
                    <p className="text-2xl font-bold text-white mt-1">{assets.filter(a => a.owner === user.address).length}</p>
                  </div>
                  <div className="bg-card p-6 rounded-xl border border-gray-700">
                    <p className="text-gray-400 text-xs uppercase font-bold">Licenses Sold</p>
                    <p className="text-2xl font-bold text-white mt-1">14</p>
                  </div>
                  <div className="bg-card p-6 rounded-xl border border-gray-700">
                     <p className="text-gray-400 text-xs uppercase font-bold">Violations Tracked</p>
                     <p className="text-2xl font-bold text-red-500 mt-1">0</p>
                     <p className="text-xs text-gray-500 mt-2">Network secure</p>
                  </div>
                </div>

                <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
                  {/* Earnings Chart */}
                  <div className="lg:col-span-2 bg-card p-6 rounded-xl border border-gray-700 h-[400px]">
                    <h3 className="text-lg font-bold mb-6 flex items-center gap-2">
                       <BarChart3 className="text-primary"/> Revenue Distribution
                    </h3>
                    <ResponsiveContainer width="100%" height="85%">
                      <BarChart data={[
                        { name: 'Mon', eth: 0.1 }, { name: 'Tue', eth: 0.3 }, { name: 'Wed', eth: 0.15 }, 
                        { name: 'Thu', eth: 0.5 }, { name: 'Fri', eth: 0.2 }, { name: 'Sat', eth: 0.8 }, { name: 'Sun', eth: 0.4 }
                      ]}>
                        <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
                        <XAxis dataKey="name" stroke="#9CA3AF" />
                        <YAxis stroke="#9CA3AF" />
                        <Tooltip contentStyle={{ backgroundColor: '#1E293B', border: 'none', borderRadius: '8px' }} />
                        <Bar dataKey="eth" fill="#4F46E5" radius={[4, 4, 0, 0]} />
                      </BarChart>
                    </ResponsiveContainer>
                  </div>

                  {/* Recent Transactions */}
                  <div className="bg-card p-6 rounded-xl border border-gray-700 overflow-hidden flex flex-col">
                    <h3 className="text-lg font-bold mb-4">Recent Activity</h3>
                    <div className="flex-1 overflow-y-auto space-y-4 pr-2">
                      {transactions.length === 0 && <p className="text-gray-500 text-sm text-center mt-10">No transactions yet.</p>}
                      {transactions.map((tx, i) => (
                        <div key={i} className="flex items-center justify-between p-3 bg-gray-800/50 rounded-lg border border-gray-700/50 text-sm">
                           <div className="flex flex-col">
                             <span className={`font-bold ${tx.type === 'Purchase' ? 'text-green-400' : 'text-blue-400'}`}>{tx.type}</span>
                             <span className="text-xs text-gray-500">{tx.hash.substr(0, 10)}...</span>
                           </div>
                           <span className="font-mono">{tx.amount} ETH</span>
                        </div>
                      ))}
                    </div>
                  </div>
                </div>
             </div>
          )}

          {/* --- DOCS TAB --- */}
          {activeTab === 'docs' && (
             <div className="space-y-12 pb-20">
                <section>
                  <h2 className="text-2xl font-bold mb-4 text-white">Project Documentation</h2>
                  <p className="text-gray-400 mb-8 max-w-3xl">
                    Technical breakdown of the Decentralized Digital Rights Management Platform, including architecture, class structure, and verification results.
                  </p>
                </section>

                <section>
                   <div className="flex items-center gap-2 mb-4">
                     <div className="w-1 h-6 bg-primary rounded-full"></div>
                     <h3 className="text-xl font-semibold">1. System Architecture</h3>
                   </div>
                   <SystemArchitecture />
                   <p className="text-sm text-gray-400 mt-4 italic">
                     Figure 1: High-level architecture demonstrating the interaction between the React frontend, RPC provider, Ethereum Smart Contracts, and IPFS storage.
                   </p>
                </section>

                <div className="grid grid-cols-1 xl:grid-cols-2 gap-8">
                  <section>
                    <div className="flex items-center gap-2 mb-4">
                      <div className="w-1 h-6 bg-secondary rounded-full"></div>
                      <h3 className="text-xl font-semibold">2. UML Class Diagram</h3>
                    </div>
                    <ClassDiagram />
                  </section>

                  <div className="space-y-8">
                    <section>
                      <div className="flex items-center gap-2 mb-4">
                        <div className="w-1 h-6 bg-yellow-500 rounded-full"></div>
                        <h3 className="text-xl font-semibold">3. Deployment Pipeline</h3>
                      </div>
                      <DeploymentPipeline />
                    </section>
                    
                    <section>
                      <div className="flex items-center gap-2 mb-4">
                         <div className="w-1 h-6 bg-green-500 rounded-full"></div>
                         <h3 className="text-xl font-semibold">4. Automated Test Results</h3>
                      </div>
                      <TestResults />
                    </section>
                  </div>
                </div>

                <section className="border-t border-gray-800 pt-8">
                   <div className="flex items-center justify-between mb-4">
                     <div className="flex items-center gap-2">
                       <div className="w-1 h-6 bg-purple-500 rounded-full"></div>
                       <h3 className="text-xl font-semibold">5. Smart Contract Source Code (Solidity)</h3>
                     </div>
                     <button onClick={copyCode} className="text-sm text-gray-400 hover:text-white flex items-center gap-2 bg-gray-800 px-3 py-1 rounded">
                       <Copy className="w-4 h-4" /> Copy Code
                     </button>
                   </div>
                   <div className="bg-[#1E1E1E] p-6 rounded-xl border border-gray-700 font-mono text-sm overflow-x-auto">
                     <div className="flex items-center gap-2 mb-4 text-gray-500 border-b border-gray-800 pb-2">
                       <Code2 className="w-4 h-4" />
                       <span>contracts/DRMPlatform.sol</span>
                     </div>
                     <pre className="text-gray-300 leading-relaxed">
                       {SOLIDITY_CODE}
                     </pre>
                   </div>
                </section>
             </div>
          )}

        </div>
      </main>
    </div>
  );
}