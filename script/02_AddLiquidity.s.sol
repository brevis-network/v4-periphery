// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";

import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {Currency} from "@uniswap/v4-core/src/types/Currency.sol";
import {StateLibrary} from "@uniswap/v4-core/src/libraries/StateLibrary.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {LiquidityAmounts} from "@uniswap/v4-core/test/utils/LiquidityAmounts.sol";

import {IPositionManager} from "../src/interfaces/IPositionManager.sol";
import {Actions} from "../src/libraries/Actions.sol";
import {ActionConstants} from "../src/libraries/ActionConstants.sol";
import {AddLiquidityConfig} from "./base/AddLiquidityConfig.sol";

interface IPositionManagerWithPermit2 is IPositionManager {
    function permit2() external view returns (IAllowanceTransfer);
}

contract AddLiquidityScript is Script, AddLiquidityConfig {
    using PoolIdLibrary for PoolKey;
    using StateLibrary for IPoolManager;

    error InvalidConfig();
    error PoolManagerMismatch(address expected, address actual);
    error AmountOverflow();
    error ZeroLiquidity();

    function run() external {
        _validateConfig();

        IPositionManagerWithPermit2 positionManager = IPositionManagerWithPermit2(POSITION_MANAGER);
        IPoolManager poolManager = IPoolManager(POOL_MANAGER);

        if (address(positionManager.poolManager()) != POOL_MANAGER) {
            revert PoolManagerMismatch(POOL_MANAGER, address(positionManager.poolManager()));
        }

        PoolKey memory poolKey = PoolKey({
            currency0: Currency.wrap(TOKEN0),
            currency1: Currency.wrap(TOKEN1),
            fee: LP_FEE,
            tickSpacing: TICK_SPACING,
            hooks: IHooks(HOOK)
        });

        (uint160 sqrtPriceX96, int24 currentTick,,) = poolManager.getSlot0(poolKey.toId());
        int24 tickLower = TICK_LOWER;
        int24 tickUpper = TICK_UPPER;

        uint256 amount0 = token0Amount();
        uint256 amount1 = token1Amount();

        uint128 liquidity = LiquidityAmounts.getLiquidityForAmounts(
            sqrtPriceX96,
            TickMath.getSqrtPriceAtTick(tickLower),
            TickMath.getSqrtPriceAtTick(tickUpper),
            amount0,
            amount1
        );
        if (liquidity == 0) revert ZeroLiquidity();

        uint128 amount0Max = _toUint128(amount0 + 1);
        uint128 amount1Max = _toUint128(amount1 + 1);

        bytes memory calls = _getMintEncoded(
            poolKey,
            tickLower,
            tickUpper,
            uint256(liquidity),
            amount0Max,
            amount1Max,
            ActionConstants.MSG_SENDER,
            bytes("")
        );

        IAllowanceTransfer permit2 = positionManager.permit2();

        vm.startBroadcast();
        _approve(address(permit2), TOKEN0);
        _approve(address(permit2), TOKEN1);
        permit2.approve(TOKEN0, POSITION_MANAGER, type(uint160).max, type(uint48).max);
        permit2.approve(TOKEN1, POSITION_MANAGER, type(uint160).max, type(uint48).max);

        uint256 tokenId = positionManager.nextTokenId();
        positionManager.modifyLiquidities(calls, block.timestamp + DEADLINE_BUFFER);
        vm.stopBroadcast();

        console2.log("minted tokenId", tokenId);
        console2.log("liquidity", liquidity);
        console2.log("currentTick", currentTick);
        console2.log("tickLower", tickLower);
        console2.log("tickUpper", tickUpper);
    }

    function _approve(address permit2, address token) internal {
        IERC20(token).approve(permit2, type(uint256).max);
    }

    function _validateConfig() internal pure {
        if (
            POOL_MANAGER == address(0) || POSITION_MANAGER == address(0) || TOKEN0 == address(0)
                || TOKEN1 == address(0) || HOOK == address(0) || TOKEN0 >= TOKEN1 || TICK_SPACING <= 0
                || TICK_LOWER >= TICK_UPPER || TICK_LOWER % TICK_SPACING != 0 || TICK_UPPER % TICK_SPACING != 0
                || TOKEN0_AMOUNT_DENOMINATOR == 0 || TOKEN1_AMOUNT_DENOMINATOR == 0 || token0Amount() == 0
                || token1Amount() == 0
        ) revert InvalidConfig();
    }

    function _getMintEncoded(
        PoolKey memory poolKey,
        int24 tickLower,
        int24 tickUpper,
        uint256 liquidity,
        uint128 amount0Max,
        uint128 amount1Max,
        address owner,
        bytes memory hookData
    ) internal pure returns (bytes memory) {
        bytes memory actions =
            abi.encodePacked(uint8(Actions.MINT_POSITION), uint8(Actions.CLOSE_CURRENCY), uint8(Actions.CLOSE_CURRENCY));

        bytes[] memory params = new bytes[](3);
        params[0] = abi.encode(
            poolKey, tickLower, tickUpper, liquidity, amount0Max, amount1Max, owner, hookData
        );
        params[1] = abi.encode(poolKey.currency0);
        params[2] = abi.encode(poolKey.currency1);

        return abi.encode(actions, params);
    }

    function _toUint128(uint256 amount) internal pure returns (uint128) {
        if (amount > type(uint128).max) revert AmountOverflow();
        return uint128(amount);
    }
}
