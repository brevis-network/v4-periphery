// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";

import {Currency} from "@uniswap/v4-core/src/types/Currency.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {SwapParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {PoolSwapTest} from "@uniswap/v4-core/src/test/PoolSwapTest.sol";

import {AddLiquidityConfig} from "./base/AddLiquidityConfig.sol";

contract SmallSwapTestScript is Script, AddLiquidityConfig {
    error InvalidConfig();
    error ManagerMismatch(address expected, address actual);
    address internal constant POOL_SWAP_TEST = address(0x39ae8501186E8F4d7b120981DDaD5db8915A6371);
    
    function run() external {
        _validateConfig();

        PoolKey memory poolKey = PoolKey({
            currency0: Currency.wrap(TOKEN0),
            currency1: Currency.wrap(TOKEN1),
            fee: LP_FEE,
            tickSpacing: TICK_SPACING,
            hooks: IHooks(HOOK)
        });

        PoolSwapTest swapHelper = PoolSwapTest(POOL_SWAP_TEST);
        if (address(swapHelper.manager()) != POOL_MANAGER) {
            revert ManagerMismatch(POOL_MANAGER, address(swapHelper.manager()));
        }

        bool zeroForOne = true; // swap token0 for token1
        address inputToken = zeroForOne ? TOKEN0 : TOKEN1;
        uint256 amountIn = 10e6;
        uint160 sqrtPriceLimitX96 = zeroForOne ? TickMath.MIN_SQRT_PRICE + 1 : TickMath.MAX_SQRT_PRICE - 1;

        vm.startBroadcast();
        IERC20(inputToken).approve(POOL_SWAP_TEST, type(uint256).max);
        swapHelper.swap(
            poolKey,
            SwapParams({zeroForOne: zeroForOne, amountSpecified: -int256(amountIn), sqrtPriceLimitX96: sqrtPriceLimitX96}),
            PoolSwapTest.TestSettings({takeClaims: false, settleUsingBurn: false}),
            bytes("")
        );
        vm.stopBroadcast();

        console2.log("inputToken", inputToken);
        console2.log("outputToken", zeroForOne ? TOKEN1 : TOKEN0);
        console2.log("amountIn", amountIn);
    }

    function _validateConfig() internal pure {
        if (
            POOL_MANAGER == address(0) || POOL_SWAP_TEST == address(0) || TOKEN0 == address(0) || TOKEN1 == address(0)
                || HOOK == address(0) || TOKEN0 >= TOKEN1
        ) revert InvalidConfig();
    }
}
