// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title LiquidityMining
 * @dev 流动性挖矿合约,支持多代币奖励
 */
contract LiquidityMining is ReentrancyGuard, Ownable {
    struct PoolInfo {
        IERC20 lpToken;           // LP 代币
        uint256 allocPoint;       // 分配点数
        uint256 lastRewardBlock;  // 上次奖励区块
        uint256 accRewardPerShare; // 累计每份额奖励
    }

    IERC20 public rewardToken;
    uint256 public rewardPerBlock;
    uint256 public startBlock;
    uint256 public totalAllocPoint;

    PoolInfo[] public poolInfo;
    mapping(uint256 => mapping(address => uint256)) public userAmount;     // 用户在每个池的质押量
    mapping(uint256 => mapping(address => uint256)) public userRewardDebt; // 用户奖励债务

    event Deposit(address indexed user, uint256 indexed pid, uint256 amount);
    event Withdraw(address indexed user, uint256 indexed pid, uint256 amount);
    event EmergencyWithdraw(address indexed user, uint256 indexed pid, uint256 amount);
    event PoolAdded(uint256 indexed pid, uint256 allocPoint, address lpToken);
    event PoolUpdated(uint256 indexed pid, uint256 allocPoint);

    constructor(
        IERC20 _rewardToken,
        uint256 _rewardPerBlock,
        uint256 _startBlock
    ) Ownable(msg.sender) {
        rewardToken = _rewardToken;
        rewardPerBlock = _rewardPerBlock;
        startBlock = _startBlock;
    }

    /**
     * @dev 添加流动性池
     * @param _allocPoint 分配点数
     * @param _lpToken LP 代币地址
     * @param _withUpdate 是否更新所有池
     */
    function add(uint256 _allocPoint, IERC20 _lpToken, bool _withUpdate) public onlyOwner {
        if (_withUpdate) {
            massUpdatePools();
        }
        uint256 lastRewardBlock = block.number > startBlock ? block.number : startBlock;
        totalAllocPoint += _allocPoint;
        poolInfo.push(PoolInfo({
            lpToken: _lpToken,
            allocPoint: _allocPoint,
            lastRewardBlock: lastRewardBlock,
            accRewardPerShare: 0
        }));
        emit PoolAdded(poolInfo.length - 1, _allocPoint, address(_lpToken));
    }

    /**
     * @dev 更新池参数
     * @param _pid 池 ID
     * @param _allocPoint 新的分配点数
     * @param _withUpdate 是否更新所有池
     */
    function set(uint256 _pid, uint256 _allocPoint, bool _withUpdate) public onlyOwner {
        if (_withUpdate) {
            massUpdatePools();
        }
        totalAllocPoint = totalAllocPoint - poolInfo[_pid].allocPoint + _allocPoint;
        poolInfo[_pid].allocPoint = _allocPoint;
        emit PoolUpdated(_pid, _allocPoint);
    }

    /**
     * @dev 获取池数量
     */
    function poolLength() external view returns (uint256) {
        return poolInfo.length;
    }

    /**
     * @dev 更新所有池的奖励
     */
    function massUpdatePools() public {
        uint256 length = poolInfo.length;
        for (uint256 pid = 0; pid < length; ++pid) {
            updatePool(pid);
        }
    }

    /**
     * @dev 更新指定池的奖励
     * @param _pid 池 ID
     */
    function updatePool(uint256 _pid) public {
        PoolInfo storage pool = poolInfo[_pid];
        if (block.number <= pool.lastRewardBlock) {
            return;
        }
        uint256 lpSupply = pool.lpToken.balanceOf(address(this));
        if (lpSupply == 0) {
            pool.lastRewardBlock = block.number;
            return;
        }
        uint256 multiplier = block.number - pool.lastRewardBlock;
        uint256 reward = (multiplier * rewardPerBlock * pool.allocPoint) / totalAllocPoint;
        pool.accRewardPerShare = pool.accRewardPerShare + (reward * 1e12) / lpSupply;
        pool.lastRewardBlock = block.number;
    }

    /**
     * @dev 获取用户待领取奖励
     * @param _pid 池 ID
     * @param _user 用户地址
     */
    function pendingReward(uint256 _pid, address _user) external view returns (uint256) {
        PoolInfo storage pool = poolInfo[_pid];
        uint256 accRewardPerShare = pool.accRewardPerShare;
        uint256 lpSupply = pool.lpToken.balanceOf(address(this));
        if (block.number > pool.lastRewardBlock && lpSupply != 0) {
            uint256 multiplier = block.number - pool.lastRewardBlock;
            uint256 reward = (multiplier * rewardPerBlock * pool.allocPoint) / totalAllocPoint;
            accRewardPerShare = accRewardPerShare + (reward * 1e12) / lpSupply;
        }
        return (userAmount[_pid][_user] * accRewardPerShare) / 1e12 - userRewardDebt[_pid][_user];
    }

    /**
     * @dev 质押 LP 代币
     * @param _pid 池 ID
     * @param _amount 质押数量
     */
    function deposit(uint256 _pid, uint256 _amount) public nonReentrant {
        PoolInfo storage pool = poolInfo[_pid];
        updatePool(_pid);
        
        uint256 pending = (userAmount[_pid][msg.sender] * pool.accRewardPerShare) / 1e12 - 
                          userRewardDebt[_pid][msg.sender];
        if (pending > 0) {
            safeRewardTransfer(msg.sender, pending);
        }
        if (_amount > 0) {
            pool.lpToken.transferFrom(address(msg.sender), address(this), _amount);
            userAmount[_pid][msg.sender] += _amount;
        }
        userRewardDebt[_pid][msg.sender] = (userAmount[_pid][msg.sender] * pool.accRewardPerShare) / 1e12;
        emit Deposit(msg.sender, _pid, _amount);
    }

    /**
     * @dev 取回 LP 代币
     * @param _pid 池 ID
     * @param _amount 取回数量
     */
    function withdraw(uint256 _pid, uint256 _amount) public nonReentrant {
        PoolInfo storage pool = poolInfo[_pid];
        require(userAmount[_pid][msg.sender] >= _amount, "Insufficient balance");
        
        updatePool(_pid);
        uint256 pending = (userAmount[_pid][msg.sender] * pool.accRewardPerShare) / 1e12 - 
                          userRewardDebt[_pid][msg.sender];
        if (pending > 0) {
            safeRewardTransfer(msg.sender, pending);
        }
        if (_amount > 0) {
            userAmount[_pid][msg.sender] -= _amount;
            pool.lpToken.transfer(address(msg.sender), _amount);
        }
        userRewardDebt[_pid][msg.sender] = (userAmount[_pid][msg.sender] * pool.accRewardPerShare) / 1e12;
        emit Withdraw(msg.sender, _pid, _amount);
    }

    /**
     * @dev 紧急取回 LP 代币(放弃奖励)
     * @param _pid 池 ID
     */
    function emergencyWithdraw(uint256 _pid) public nonReentrant {
        PoolInfo storage pool = poolInfo[_pid];
        uint256 amount = userAmount[_pid][msg.sender];
        userAmount[_pid][msg.sender] = 0;
        userRewardDebt[_pid][msg.sender] = 0;
        pool.lpToken.transfer(address(msg.sender), amount);
        emit EmergencyWithdraw(msg.sender, _pid, amount);
    }

    /**
     * @dev 安全转移奖励代币
     * @param _to 接收地址
     * @param _amount 数量
     */
    function safeRewardTransfer(address _to, uint256 _amount) internal {
        uint256 rewardBal = rewardToken.balanceOf(address(this));
        if (_amount > rewardBal) {
            rewardToken.transfer(_to, rewardBal);
        } else {
            rewardToken.transfer(_to, _amount);
        }
    }
}
