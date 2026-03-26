// We require the Hardhat Runtime Environment explicitly here. This is optional
// but useful for running the script in a standalone fashion through `node <script>`.
const hre = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();

  console.log("Deploying contracts with the account:", deployer.address);
  console.log("Account balance:", (await deployer.provider.getBalance(deployer.address)).toString());

  // 部署 Token 合约
  console.log("\n📦 Deploying Token contracts...");
  
  const Token = await ethers.getContractFactory("Token");
  const stakingToken = await Token.deploy("Staking Token", "STK", 1000000);
  console.log("✅ Staking Token deployed to:", stakingToken.target);
  
  const rewardToken = await Token.deploy("Reward Token", "RWD", 1000000);
  console.log("✅ Reward Token deployed to:", rewardToken.target);

  // 部署 Staking 合约
  console.log("\n📦 Deploying Staking contract...");
  const Staking = await ethers.getContractFactory("Staking");
  const staking = await Staking.deploy(stakingToken.target, rewardToken.target);
  console.log("✅ Staking contract deployed to:", staking.target);

  // 部署 LiquidityMining 合约
  console.log("\n📦 Deploying LiquidityMining contract...");
  const LiquidityMining = await ethers.getContractFactory("LiquidityMining");
  const liquidityMining = await LiquidityMining.deploy(
    rewardToken.target,
    100, // 每区块奖励
    0    // 起始区块
  );
  console.log("✅ LiquidityMining contract deployed to:", liquidityMining.target);

  // 部署 DEX 合约
  console.log("\n📦 Deploying SimpleDEX contract...");
  const SimpleDEX = await ethers.getContractFactory("SimpleDEX");
  const dex = await SimpleDEX.deploy(stakingToken.target, rewardToken.target);
  console.log("✅ SimpleDEX contract deployed to:", dex.target);

  console.log("\n🎉 All contracts deployed successfully!\n");
  console.log("📋 Contract Addresses:");
  console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
  console.log("Staking Token:    ", stakingToken.target);
  console.log("Reward Token:     ", rewardToken.target);
  console.log("Staking:          ", staking.target);
  console.log("LiquidityMining:  ", liquidityMining.target);
  console.log("SimpleDEX:        ", dex.target);
  console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n");

  // 保存部署地址
  const addresses = {
    stakingToken: stakingToken.target,
    rewardToken: rewardToken.target,
    staking: staking.target,
    liquidityMining: liquidityMining.target,
    dex: dex.target
  };
  
  console.log("💾 Save these addresses for your frontend integration:");
  console.log(JSON.stringify(addresses, null, 2));
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
