// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title SimpleDEX
 * @dev 简单的自动做市商(AMM)去中心化交易所
 */
contract SimpleDEX is ReentrancyGuard, Ownable {
    IERC20 public token0;
    IERC20 public token1;
    
    uint256 public reserve0;
    uint256 public reserve1;
    
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    
    uint256 public constant FEE_NUMERATOR = 997;
    uint256 public constant FEE_DENOMINATOR = 1000;
    uint256 public constant MINIMUM_LIQUIDITY = 10 ** 3;
    
    event Mint(address indexed sender, uint256 amount0, uint256 amount1);
    event Burn(address indexed sender, uint256 amount0, uint256 amount1, address indexed to);
    event Swap(
        address indexed sender,
        uint256 amount0In,
        uint256 amount1In,
        uint256 amount0Out,
        uint256 amount1Out,
        address indexed to
    );
    event Sync(uint256 reserve0, uint256 reserve1);

    constructor(address _token0, address _token1) Ownable(msg.sender) {
        token0 = IERC20(_token0);
        token1 = IERC20(_token1);
    }

    /**
     * @dev 更新储备量
     */
    function _update(uint256 _reserve0, uint256 _reserve1) private {
        reserve0 = _reserve0;
        reserve1 = _reserve1;
        emit Sync(_reserve0, _reserve1);
    }

    /**
     * @dev 铸造流动性代币
     */
    function _mint(address _to, uint256 _amount) private {
        totalSupply += _amount;
        balanceOf[_to] += _amount;
    }

    /**
     * @dev 销毁流动性代币
     */
    function _burn(address _from, uint256 _amount) private {
        balanceOf[_from] -= _amount;
        totalSupply -= _amount;
    }

    /**
     * @dev 添加流动性
     * @param _amount0Desired token0 期望数量
     * @param _amount1Desired token1 期望数量
     * @param _amount0Min token0 最小数量
     * @param _amount1Min token1 最小数量
     * @param _to 接收流动性代币的地址
     */
    function addLiquidity(
        uint256 _amount0Desired,
        uint256 _amount1Desired,
        uint256 _amount0Min,
        uint256 _amount1Min,
        address _to
    ) external nonReentrant returns (uint256 amount0, uint256 amount1, uint256 liquidity) {
        (uint256 _reserve0, uint256 _reserve1) = (reserve0, reserve1);
        
        if (_reserve0 == 0 && _reserve1 == 0) {
            (amount0, amount1) = (_amount0Desired, _amount1Desired);
        } else {
            uint256 amount1Optimal = (_amount0Desired * _reserve1) / _reserve0;
            if (amount1Optimal <= _amount1Desired) {
                require(amount1Optimal >= _amount1Min, "Insufficient amount1");
                (amount0, amount1) = (_amount0Desired, amount1Optimal);
            } else {
                uint256 amount0Optimal = (_amount1Desired * _reserve0) / _reserve1;
                require(amount0Optimal >= _amount0Min, "Insufficient amount0");
                (amount0, amount1) = (amount0Optimal, _amount1Desired);
            }
        }

        token0.transferFrom(msg.sender, address(this), amount0);
        token1.transferFrom(msg.sender, address(this), amount1);

        uint256 _totalSupply = totalSupply;
        if (_totalSupply == 0) {
            liquidity = sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
            _mint(address(0), MINIMUM_LIQUIDITY);
        } else {
            liquidity = min(
                (amount0 * _totalSupply) / _reserve0,
                (amount1 * _totalSupply) / _reserve1
            );
        }
        require(liquidity > 0, "Insufficient liquidity minted");
        _mint(_to, liquidity);

        _update(token0.balanceOf(address(this)), token1.balanceOf(address(this)));
        emit Mint(msg.sender, amount0, amount1);
    }

    /**
     * @dev 移除流动性
     * @param _liquidity 要移除的流动性数量
     * @param _amount0Min token0 最小数量
     * @param _amount1Min token1 最小数量
     * @param _to 接收代币的地址
     */
    function removeLiquidity(
        uint256 _liquidity,
        uint256 _amount0Min,
        uint256 _amount1Min,
        address _to
    ) external nonReentrant returns (uint256 amount0, uint256 amount1) {
        uint256 _totalSupply = totalSupply;
        amount0 = (_liquidity * reserve0) / _totalSupply;
        amount1 = (_liquidity * reserve1) / _totalSupply;
        require(amount0 >= _amount0Min, "Insufficient amount0");
        require(amount1 >= _amount1Min, "Insufficient amount1");

        _burn(msg.sender, _liquidity);
        token0.transfer(_to, amount0);
        token1.transfer(_to, amount1);

        _update(token0.balanceOf(address(this)), token1.balanceOf(address(this)));
        emit Burn(msg.sender, amount0, amount1, _to);
    }

    /**
     * @dev 代币交换
     * @param _amount0Out 输出的 token0 数量
     * @param _amount1Out 输出的 token1 数量
     * @param _to 接收代币的地址
     */
    function swap(
        uint256 _amount0Out,
        uint256 _amount1Out,
        address _to
    ) external nonReentrant {
        require(_amount0Out > 0 || _amount1Out > 0, "Insufficient output amount");
        require(_amount0Out < reserve0 && _amount1Out < reserve1, "Insufficient liquidity");

        uint256 balance0 = token0.balanceOf(address(this));
        uint256 balance1 = token1.balanceOf(address(this));
        
        uint256 amount0In = balance0 > reserve0 - _amount0Out ? 
            balance0 - (reserve0 - _amount0Out) : 0;
        uint256 amount1In = balance1 > reserve1 - _amount1Out ? 
            balance1 - (reserve1 - _amount1Out) : 0;

        require(amount0In > 0 || amount1In > 0, "Insufficient input amount");

        // 调整手续费
        balance0 = token0.balanceOf(address(this)) - amount0In * (FEE_DENOMINATOR - FEE_NUMERATOR) / FEE_DENOMINATOR;
        balance1 = token1.balanceOf(address(this)) - amount1In * (FEE_DENOMINATOR - FEE_NUMERATOR) / FEE_DENOMINATOR;

        // 验证 K 值
        require(balance0 * balance1 >= reserve0 * reserve1, "K");

        if (_amount0Out > 0) token0.transfer(_to, _amount0Out);
        if (_amount1Out > 0) token1.transfer(_to, _amount1Out);

        _update(token0.balanceOf(address(this)), token1.balanceOf(address(this)));
        emit Swap(
            msg.sender,
            amount0In,
            amount1In,
            _amount0Out,
            _amount1Out,
            _to
        );
    }

    /**
     * @dev 获取代币价格
     */
    function getPrice() external view returns (uint256) {
        require(reserve0 > 0 && reserve1 > 0, "No liquidity");
        return (reserve1 * 1e18) / reserve0;
    }

    /**
     * @dev 计算平方根
     */
    function sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }

    /**
     * @dev 返回较小值
     */
    function min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}
