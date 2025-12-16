require("@nomicfoundation/hardhat-toolbox");

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
  solidity: {
    version: "0.8.20", // 建议使用 0.8.20 或更高版本
    settings: {
      optimizer: {
        enabled: true,
        runs: 200,
      },
      // 启用 IR 管道，解决 memory 到 storage 数组复制的问题
      viaIR: true, 
    },
  },
};