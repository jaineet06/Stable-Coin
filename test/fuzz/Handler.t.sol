// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Test} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {MockV3Aggregator} from "../mocks/MockV3Aggregator.sol";

contract Handler is Test {
    DSCEngine engine;
    DecentralizedStableCoin dsc;

    ERC20Mock weth;
    ERC20Mock wbtc;

    MockV3Aggregator ethUsdPriceFeed;

    uint256 public constant MAX_DEPOSIT_SIZE = type(uint96).max;

    address[] public userWhoDepositedCollateral;

    constructor(DSCEngine _engine, DecentralizedStableCoin _dsc) {
        engine = _engine;
        dsc = _dsc;

        address[] memory collateral = engine.getCollateralAddresses();
        weth = ERC20Mock(collateral[0]);
        wbtc = ERC20Mock(collateral[1]);

        ethUsdPriceFeed = MockV3Aggregator(engine.getTokenCollateralPriceFeed(address(weth)));
    }

    function depositCollateral(uint256 collateralSeed, uint256 amount) public {
        ERC20Mock collateral = _getCollateralAddressFromSeed(collateralSeed);
        amount = bound(amount, 1, MAX_DEPOSIT_SIZE);

        vm.startPrank(msg.sender);
        collateral.mint(msg.sender, amount);
        collateral.approve(address(engine), amount);
        engine.depositCollateral(address(collateral), amount);
        vm.stopPrank();
        userWhoDepositedCollateral.push(msg.sender);
    }

    function mintDSC(uint256 amount, uint256 addressSeed) public {
        if (userWhoDepositedCollateral.length == 0) return;
        address sender = userWhoDepositedCollateral[addressSeed % userWhoDepositedCollateral.length];
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = engine.getAccountInformation(sender);
        uint256 maxDscToMint = (collateralValueInUsd / 2) - totalDscMinted;
        if (maxDscToMint < 0) return;
        amount = bound(amount, 0, maxDscToMint);
        if (amount == 0) return;
        vm.startPrank(sender);
        engine.mintDsc(amount);
        vm.stopPrank();
    }

    function redeemCollateral(uint256 collateralSeed, uint256 amount) public {
        ERC20Mock collateral = _getCollateralAddressFromSeed(collateralSeed);
        uint256 maxRedeemable = engine.getCollateralBalanceOfUser(address(collateral), msg.sender);
        amount = bound(amount, 0, maxRedeemable);
        if (amount == 0) return;
        engine.redeemCollateral(address(collateral), amount);
    }

    // function updatePriceFeed(uint96 newPrice) public {
    //     int256 newPriceInt = int256(uint256(newPrice));
    //     ethUsdPriceFeed.updateAnswer(newPriceInt);
    // }

    function _getCollateralAddressFromSeed(uint256 seed) private view returns (ERC20Mock) {
        if (seed % 2 == 0) return weth;
        return wbtc;
    }
}
