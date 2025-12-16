(() => {
  const { ethers } = window; // may be undefined if CDN blocked; handled in connectWallet

  let provider;
  let signer;
  let userAddress;
  let tokenContract;
  let registryContract;
  let registryIface;
  let saleContract;
  let currentImageInfo = null;

  function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
  }

  const registryAbi = [
    {
      inputs: [
        { internalType: "string", name: "cid", type: "string" },
        { internalType: "uint256", name: "priceInIMG", type: "uint256" },
      ],
      name: "registerImage",
      outputs: [{ internalType: "uint256", name: "imageId", type: "uint256" }],
      stateMutability: "nonpayable",
      type: "function",
    },
    {
      inputs: [
        { internalType: "uint256", name: "imageId", type: "uint256" },
        { internalType: "uint8", name: "licenseType", type: "uint8" },
      ],
      name: "buyLicense",
      outputs: [],
      stateMutability: "nonpayable",
      type: "function",
    },
    {
      inputs: [{ internalType: "uint256", name: "imageId", type: "uint256" }],
      name: "getImageInfo",
      outputs: [
        { internalType: "address", name: "creator", type: "address" },
        { internalType: "string", name: "cid", type: "string" },
        { internalType: "uint256", name: "priceInIMG", type: "uint256" },
        { internalType: "uint256", name: "totalLicenses", type: "uint256" },
        { internalType: "uint256", name: "registeredAt", type: "uint256" },
      ],
      stateMutability: "view",
      type: "function",
    },
    {
      inputs: [],
      name: "platformFeeBps",
      outputs: [{ internalType: "uint256", name: "", type: "uint256" }],
      stateMutability: "view",
      type: "function",
    },
    {
      inputs: [{ internalType: "string", name: "cid", type: "string" }],
      name: "getImageIdByCid",
      outputs: [
        { internalType: "bool", name: "exists", type: "bool" },
        { internalType: "uint256", name: "imageId", type: "uint256" },
      ],
      stateMutability: "view",
      type: "function",
    },
    {
      inputs: [{ internalType: "string", name: "cid", type: "string" }],
      name: "isCidRegistered",
      outputs: [{ internalType: "bool", name: "", type: "bool" }],
      stateMutability: "view",
      type: "function",
    },
    {
      inputs: [{ internalType: "uint256", name: "imageId", type: "uint256" }, { internalType: "address", name: "user", type: "address" }],
      name: "hasLicense",
      outputs: [{ internalType: "bool", name: "", type: "bool" }],
      stateMutability: "view",
      type: "function",
    },
  ];

  const saleAbi = [
    {
      inputs: [],
      name: "tokensPerEth",
      outputs: [{ internalType: "uint256", name: "", type: "uint256" }],
      stateMutability: "view",
      type: "function",
    },
    {
      inputs: [],
      name: "buyTokens",
      outputs: [],
      stateMutability: "payable",
      type: "function",
    },
  ];

  const tokenAbi = [
    {
      inputs: [
        { internalType: "address", name: "spender", type: "address" },
        { internalType: "uint256", name: "amount", type: "uint256" },
      ],
      name: "approve",
      outputs: [{ internalType: "bool", name: "", type: "bool" }],
      stateMutability: "nonpayable",
      type: "function",
    },
    {
      inputs: [{ internalType: "address", name: "account", type: "address" }],
      name: "balanceOf",
      outputs: [{ internalType: "uint256", name: "", type: "uint256" }],
      stateMutability: "view",
      type: "function",
    },
  ];

  const els = {
    network: document.getElementById("network"),
    account: document.getElementById("account"),
    connectBtn: document.getElementById("connectBtn"),
    applyConfig: document.getElementById("applyConfig"),
    tokenAddress: document.getElementById("tokenAddress"),
    registryAddress: document.getElementById("registryAddress"),
    w3sToken: document.getElementById("w3sToken"),
    fileInput: document.getElementById("fileInput"),
    cidInput: document.getElementById("cidInput"),
    priceInput: document.getElementById("priceInput"),
    registerBtn: document.getElementById("registerBtn"),
    registerResult: document.getElementById("registerResult"),
    registeredId: document.getElementById("registeredId"),
    imageIdInput: document.getElementById("imageIdInput"),
    licenseTypeInput: document.getElementById("licenseTypeInput"),
    buyBtn: document.getElementById("buyBtn"),
    buyResult: document.getElementById("buyResult"),
    fetchInfoBtn: document.getElementById("fetchInfoBtn"),
    imageInfo: document.getElementById("imageInfo"),
    cidLookup: document.getElementById("cidLookup"),
    cidResult: document.getElementById("cidResult"),
    cidLookupBtn: document.getElementById("cidLookupBtn"),
    checkLicenseBtn: document.getElementById("checkLicenseBtn"),
    checkAddrInput: document.getElementById("checkAddrInput"),
    checkResult: document.getElementById("checkResult"),
    saleAddress: document.getElementById("saleAddress"),
    saleEthInput: document.getElementById("saleEthInput"),
    buyTokensBtn: document.getElementById("buyTokensBtn"),
    saleResult: document.getElementById("saleResult"),
    toast: document.getElementById("toast"),
  };

  function showToast(msg, type = "success") {
    els.toast.textContent = msg;
    els.toast.className = `toast ${type === "error" ? "error" : "success"}`;
    els.toast.classList.remove("hidden");
    setTimeout(() => els.toast.classList.add("hidden"), 4000);
  }

  async function connectWallet() {
    try {
      if (!ethers) {
        showToast("Ethers.js not loaded (CDN blocked?)", "error");
        return;
      }
      if (!window.ethereum) {
        showToast("MetaMask not found", "error");
        return;
      }
      provider = new ethers.BrowserProvider(window.ethereum);
      const accounts = await provider.send("eth_requestAccounts", []);
      if (!accounts || accounts.length === 0) throw new Error("No account returned");
      signer = await provider.getSigner();
      userAddress = accounts[0];
      const network = await provider.getNetwork();
      els.account.textContent = userAddress;
      els.network.textContent = `Chain ${network.chainId.toString()}`;
      showToast("Wallet connected");
      initContracts();
    } catch (err) {
      console.error("connect error", err);
      showToast(err.message || "Failed to connect wallet", "error");
    }
  }

  function initContracts() {
    if (!signer) return;
    const tokenAddr = els.tokenAddress.value.trim();
    const regAddr = els.registryAddress.value.trim();
    const saleAddr = (els.saleAddress?.value || "").trim();
    tokenContract = new ethers.Contract(tokenAddr, tokenAbi, signer);
    registryContract = new ethers.Contract(regAddr, registryAbi, signer);
    registryIface = new ethers.Interface(registryAbi);
    saleContract = saleAddr ? new ethers.Contract(saleAddr, saleAbi, signer) : null;
  }

  async function uploadToWeb3(token, file) {
    if (!token) throw new Error("Provide Web3.Storage token or paste CID manually");
    if (!file) throw new Error("No file selected");
    let lastErr;
    const maxAttempts = 3;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        const res = await fetch("https://api.web3.storage/upload", {
          method: "POST",
          headers: {
            Authorization: `Bearer ${token}`,
            "X-NAME": file.name,
          },
          body: file,
        });
        if (!res.ok) {
          throw new Error(`Upload failed: ${res.status}`);
        }
        const body = await res.json();
        if (!body.cid) throw new Error("No CID returned");
        return body.cid;
      } catch (err) {
        lastErr = err;
        if (attempt < maxAttempts) {
          await sleep(400 * attempt); // backoff
          continue;
        }
      }
    }
    throw new Error(`${lastErr?.message || "Upload failed"}; paste an existing CID to skip upload`);
  }

  async function handleRegister() {
    if (!ethers) {
      showToast("Ethers.js not loaded", "error");
      return;
    }
    if (!registryContract) {
      showToast("Connect wallet first", "error");
      return;
    }
    try {
      const priceRaw = els.priceInput.value;
      if (!priceRaw || Number(priceRaw) <= 0) throw new Error("Price must be > 0");
      const price = ethers.parseEther(priceRaw);

      let cid = els.cidInput.value.trim();
      if (!cid) {
        const file = els.fileInput.files[0];
        cid = await uploadToWeb3(els.w3sToken.value.trim(), file);
        els.cidInput.value = cid;
      }
      // Pre-check duplicate CID
      const existsCheck = await registryContract.getImageIdByCid(cid);
      if (existsCheck[0]) {
        els.registerResult.textContent = "CID already registered";
        showToast("CID already registered", "error");
        return;
      }

      els.registerResult.textContent = "Sending transaction...";
      const tx = await registryContract.registerImage(cid, price);
      const receipt = await tx.wait();
      // Use event log to derive imageId to avoid relying on view functions
      let eventLog = receipt.logs.find((l) => l.fragment && l.fragment.name === "ImageRegistered");
      if (!eventLog && registryIface) {
        // parse raw logs
        for (const l of receipt.logs) {
          try {
            const parsed = registryIface.parseLog(l);
            if (parsed && parsed.name === "ImageRegistered") {
              eventLog = { args: parsed.args };
              break;
            }
          } catch (_) {
            continue;
          }
        }
      }
      let imageIdText = "";
      if (eventLog && eventLog.args && eventLog.args.imageId !== undefined) {
        imageIdText = eventLog.args.imageId.toString();
      }
      els.registerResult.textContent = `Registered CID ${cid} (tx ${tx.hash})`;
      els.registeredId.textContent = imageIdText ? `imageId: ${imageIdText}` : "imageId: (check explorer/logs)";
      showToast("Image registered");
    } catch (err) {
      console.error("register error", err);
      els.registerResult.textContent = err.message || "Registration failed";
      showToast(err.message || "Registration failed", "error");
    }
  }

  async function fetchImageInfo() {
    if (!ethers) {
      showToast("Ethers.js not loaded", "error");
      return;
    }
    if (!registryContract) {
      showToast("Connect wallet first", "error");
      return;
    }
    const id = els.imageIdInput.value;
    if (!id) {
      showToast("Enter imageId", "error");
      return;
    }
    try {
      const info = await registryContract.getImageInfo(id);
      currentImageInfo = info;
      const priceImg = ethers.formatEther(info.priceInIMG);
      const date = new Date(Number(info.registeredAt) * 1000).toLocaleString();
      els.imageInfo.textContent = `Creator: ${info.creator}\nCID: ${info.cid}\nPrice: ${priceImg} IMG\nLicenses sold: ${info.totalLicenses}\nRegistered: ${date}`;
      showToast("Image info fetched");
    } catch (err) {
      console.error("fetch info error", err);
      els.imageInfo.textContent = err.message || "Fetch failed";
      showToast(err.message || "Fetch failed", "error");
    }
  }

  async function handleBuy() {
    if (!ethers) {
      showToast("Ethers.js not loaded", "error");
      return;
    }
    if (!tokenContract || !registryContract) {
      showToast("Connect wallet first", "error");
      return;
    }
    const id = els.imageIdInput.value;
    const licenseType = Number(els.licenseTypeInput.value);
    if (!id || !licenseType) {
      showToast("Provide imageId and licenseType", "error");
      return;
    }
    try {
      // Pull price from contract to avoid user error
      const info = currentImageInfo || (await registryContract.getImageInfo(id));
      const price = info.priceInIMG;
      // compute platform/creator split for display
      const feeBps = await registryContract.platformFeeBps();
      const platformFee = (price * feeBps) / 10000n;
      const creatorAmount = price - platformFee;
      els.buyResult.textContent = "Approving token spend...";
      const approveTx = await tokenContract.approve(registryContract.target, price);
      await approveTx.wait();

      els.buyResult.textContent = "Buying license...";
      const buyTx = await registryContract.buyLicense(id, licenseType);
      await buyTx.wait();

      const spent = ethers.formatEther(price);
      const creatorEarned = ethers.formatEther(creatorAmount);
      const platformEarned = ethers.formatEther(platformFee);
      els.buyResult.textContent = `Purchased license (tx ${buyTx.hash})\nSpent: ${spent} IMG\nCreator earned: ${creatorEarned} IMG\nPlatform earned: ${platformEarned} IMG`;
      showToast("License purchased");
    } catch (err) {
      console.error("buy error", err);
      els.buyResult.textContent = err.message || "Purchase failed";
      showToast(err.message || "Purchase failed", "error");
    }
  }

  async function handleCidLookup() {
    if (!ethers) {
      showToast("Ethers.js not loaded", "error");
      return;
    }
    if (!registryContract) {
      showToast("Connect wallet first", "error");
      return;
    }
    const cid = els.cidLookup.value.trim();
    if (!cid) {
      showToast("Enter CID", "error");
      return;
    }
    try {
      const result = await registryContract.getImageIdByCid(cid);
      if (result[0] === false) {
        els.cidResult.textContent = "CID not registered";
      } else {
        const id = result[1];
        const info = await registryContract.getImageInfo(id);
        const priceImg = ethers.formatEther(info.priceInIMG);
        els.cidResult.textContent = `imageId: ${id}\ncreator: ${info.creator}\nprice: ${priceImg} IMG\nlicenses: ${info.totalLicenses}\nregisteredAt: ${new Date(Number(info.registeredAt) * 1000).toLocaleString()}`;
      }
      showToast("CID lookup done");
    } catch (err) {
      console.error("cid lookup error", err);
      els.cidResult.textContent = err.message || "Lookup failed";
      showToast(err.message || "Lookup failed", "error");
    }
  }

  async function handleLicenseCheck() {
    if (!ethers) {
      showToast("Ethers.js not loaded", "error");
      return;
    }
    if (!registryContract) {
      showToast("Connect wallet first", "error");
      return;
    }
    const id = els.imageIdInput.value;
    if (!id) {
      showToast("Enter imageId", "error");
      return;
    }
    let addr = els.checkAddrInput.value.trim();
    if (!addr) {
      if (!userAddress) {
        showToast("Provide address or connect wallet", "error");
        return;
      }
      addr = userAddress;
    }
    try {
      const has = await registryContract.hasLicense(id, addr);
      els.checkResult.textContent = has ? `${addr} owns a license for image ${id}` : `${addr} does NOT own a license for image ${id}`;
      showToast("License check done");
    } catch (err) {
      console.error("license check error", err);
      els.checkResult.textContent = err.message || "License check failed";
      showToast(err.message || "License check failed", "error");
    }
  }

  els.connectBtn.addEventListener("click", connectWallet);
  els.applyConfig.addEventListener("click", () => {
    initContracts();
    showToast("Config applied");
  });
  els.registerBtn.addEventListener("click", handleRegister);
  els.fetchInfoBtn.addEventListener("click", fetchImageInfo);
  els.buyBtn.addEventListener("click", handleBuy);
  els.cidLookupBtn.addEventListener("click", handleCidLookup);
  els.checkLicenseBtn.addEventListener("click", handleLicenseCheck);
  els.buyTokensBtn.addEventListener("click", handleBuyTokens);

  // Autoload defaults if MetaMask already connected
  if (window.ethereum && window.ethereum.selectedAddress) {
    connectWallet();
  }

  async function handleBuyTokens() {
    if (!ethers) {
      showToast("Ethers.js not loaded", "error");
      return;
    }
    if (!saleContract) {
      showToast("Sale contract not set", "error");
      return;
    }
    const ethRaw = els.saleEthInput.value;
    if (!ethRaw || Number(ethRaw) <= 0) {
      showToast("Enter ETH amount", "error");
      return;
    }
    try {
      const ethValue = ethers.parseEther(ethRaw);
      const rate = await saleContract.tokensPerEth();
      const expectedTokens = (ethValue * rate) / ethers.parseEther("1");

      els.saleResult.textContent = "Buying IMG...";
      const tx = await saleContract.buyTokens({ value: ethValue });
      await tx.wait();
      els.saleResult.textContent = `Bought ~${ethers.formatEther(expectedTokens)} IMG (tx ${tx.hash})`;
      showToast("Token purchase done");
    } catch (err) {
      console.error("buy tokens error", err);
      els.saleResult.textContent = err.message || "Token purchase failed";
      showToast(err.message || "Token purchase failed", "error");
    }
  }
})();
