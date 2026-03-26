# DeFi Smart Contracts

一个包含常见 DeFi 功能的智能合约集合,使用 Solidity 编写。

## 📋 项目概述

本项目包含以下核心 DeFi 合约:

- **Token (ERC20)**: 标准代币合约
- **Staking**: 代币质押获取奖励
- **LiquidityMining**: 流动性挖矿合约
- **SimpleDEX**: 简单的去中心化交易所

## 🛠 技术栈

- Solidity ^0.8.19
- Hardhat - 开发框架
- OpenZeppelin - 安全合约库
- Ethers.js - 与以太坊交互

## 📦 安装

```bash
# 安装依赖
npm install

# 安装 Hardhat
npm install --save-dev hardhat
```

## 🚀 快速开始

```bash
# 编译合约
npx hardhat compile

# 运行测试
npx hardhat test

# 部署到本地网络
npx hardhat run scripts/deploy.js
```

## 📄 合约说明

### 1. Token.sol (ERC20 代币)

标准 ERC20 代币合约,支持:
- 代币转账
- 授权机制
- 铸造和销毁

```solidity
// 示例: 部署代币
const Token = await ethers.getContractFactory("Token");
const token = await Token.deploy("My Token", "MTK", 1000000);
```

### 2. Staking.sol (质押合约)

代币质押合约,功能包括:
- 质押代币获取奖励
- 实时奖励计算
- 取消质押
- 奖励提取

**特点**:
- APY (年化收益率) 可配置
- 自动复利
- 紧急提取功能

### 3. LiquidityMining.sol (流动性挖矿)

流动性挖矿激励合约:
- 多代币奖励池
- 动态奖励分配
- 用户份额追踪

### 4. SimpleDEX.sol (去中心化交易所)

简单的 AMM (自动做市商) DEX:
- 流动性池管理
- 代币交换
- 流动性提供者奖励
- 手续费机制

## 🔒 安全特性

- ✅ 使用 OpenZeppelin 安全合约
- ✅ 重入攻击防护
- ✅ 整数溢出保护
- ✅ 访问控制
- ✅ 紧急暂停功能

## 🧪 测试

```bash
# 运行所有测试
npx hardhat test

# 运行特定测试文件
npx hardhat test test/Staking.test.js

# 查看测试覆盖率
npx hardhat coverage
```

## 📊 Gas 优化

合约经过 Gas 优化:
- 使用 `unchecked` 块减少溢出检查
- 存储优化 (packing)
- 批量操作支持

## 🌐 部署网络

支持部署到:
- Ethereum 主网/测试网
- BSC (Binance Smart Chain)
- Polygon
- Arbitrum
- 其他 EVM 兼容链

## 📝 License

MIT License

## 🤝 贡献

欢迎提交 Issue 和 Pull Request!

## ⚠️ 免责声明

本项目仅供学习和研究使用,未经安全审计,请勿在生产环境直接使用。

## 📞 联系方式

- GitHub: [@xiaozhi308](https://github.com/xiaozhi308)
