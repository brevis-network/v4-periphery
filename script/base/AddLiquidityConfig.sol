// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {LPFeeLibrary} from "@uniswap/v4-core/src/libraries/LPFeeLibrary.sol";

/// @notice Shared config for add-liquidity script.
/// @dev Update these values per deployment/network.
abstract contract AddLiquidityConfig {
    // Core addresses.
    address internal constant POOL_MANAGER = address(0x360E68faCcca8cA495c1B759Fd9EEe466db9FB32);
    address internal constant POSITION_MANAGER = address(0xcF1EAFC6928dC385A342E7C6491d371d2871458b);

    // Pool currencies + hook.
    address internal constant TOKEN0 = address(0x1E4a5963aBFD975d8c9021ce480b42188849D41d);
    address internal constant TOKEN1 = address(0x5A77f1443D16ee5761d310e38b62f77f726bC71c);
    address internal constant HOOK = address(0x05F2527490b8A893846B1E91651e91c805d79acc);

    // Pool configuration.
    // Dynamic-fee flag in the current v4-core version is LPFeeLibrary.DYNAMIC_FEE_FLAG (0x800000).
    uint24 internal constant LP_FEE = LPFeeLibrary.DYNAMIC_FEE_FLAG;
    int24 internal constant TICK_SPACING = 10;
    // Fixed position range. Must be multiples of TICK_SPACING.
    int24 internal constant TICK_LOWER = 196000;
    int24 internal constant TICK_UPPER = 201000;

    // Token decimals.
    uint8 internal constant TOKEN0_DECIMALS = 6;
    uint8 internal constant TOKEN1_DECIMALS = 18;

    // Human-readable amounts to deposit (supports fractional amounts via numerator/denominator).
    // token0 = 1000 / 1 = 1000.0
    uint256 internal constant TOKEN0_AMOUNT_NUMERATOR = 200;
    uint256 internal constant TOKEN0_AMOUNT_DENOMINATOR = 1;
    // token1 = 1 / 10 = 0.1 (for 18-dec tokens like WETH)
    uint256 internal constant TOKEN1_AMOUNT_NUMERATOR = 1;
    uint256 internal constant TOKEN1_AMOUNT_DENOMINATOR = 10;

    // tx deadline buffer.
    uint256 internal constant DEADLINE_BUFFER = 600;

    function token0Amount() internal pure returns (uint256) {
        return _scaleAmount(TOKEN0_AMOUNT_NUMERATOR, TOKEN0_AMOUNT_DENOMINATOR, TOKEN0_DECIMALS);
    }

    function token1Amount() internal pure returns (uint256) {
        return _scaleAmount(TOKEN1_AMOUNT_NUMERATOR, TOKEN1_AMOUNT_DENOMINATOR, TOKEN1_DECIMALS);
    }

    function _scaleAmount(uint256 numerator, uint256 denominator, uint8 decimals) private pure returns (uint256) {
        return numerator * (10 ** decimals) / denominator;
    }
}
