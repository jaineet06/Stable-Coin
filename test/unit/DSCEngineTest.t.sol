//SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Test} from "forge-std/Test.sol";
import {DeployDSC} from "../../script/DeployDSC.s.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {MockV3Aggregator} from "../mocks/MockV3Aggregator.sol";

contract DSCEngineTest is Test {
    DeployDSC deployer;
    DecentralizedStableCoin dsc;
    DSCEngine engine;
    HelperConfig config;

    address weth;
    address ethUsdPriceFeed;

    address public USER = makeAddr("user");
    uint256 public constant ERC20_STARTING_BALANCE = 10 ether;
    uint256 public constant COLLATERAL_AMOUNT = 10 ether;
    uint256 public constant AMOUNT_TO_MINT = 100 ether;
    uint256 public constant MIN_HEALTH_FACTOR = 1e18;

    address public LIQUIDATOR = makeAddr("liquidator");
    uint256 public constant DEBT_TO_COVER = 20 ether;

    address[] public tokenAddresses;
    address[] public priceFeedAddresses;

    event CollateralRedeemed(
        address indexed redeemedFrom, address indexed redeemedTo, address indexed tokenAddress, uint256 collateralAmount
    );

    function setUp() public {
        deployer = new DeployDSC();
        (dsc, engine, config) = deployer.run();
        (ethUsdPriceFeed,, weth,,) = config.activeNetworkConfig();
        ERC20Mock(weth).mint(USER, ERC20_STARTING_BALANCE);
    }

    /////////////////////////////
    ///   Constructor Tests   ///
    /////////////////////////////

    function testIfTokenAddressLengthMatchesPriceFeedAddress() public {
        tokenAddresses.push(weth);

        vm.expectRevert(DSCEngine.DSCEngine__TokenAddressesAndPriceFeedAddressesMustBeSameLength.selector);
        new DSCEngine(tokenAddresses, priceFeedAddresses, address(dsc));
    }

    ///////////////////////
    ///   Price Tests   ///
    ///////////////////////

    function testGetUSDValue() public {
        uint256 ethAmount = 15e18;
        uint256 expectedUsd = 30000e18;

        uint256 actualUsd = engine.getUsdValue(weth, ethAmount);
        assertEq(expectedUsd, actualUsd);
    }

    function testGetTokenAmountForUsd() public {
        uint256 usdAmount = 100 ether;
        uint256 expectedAmount = 0.05 ether;

        uint256 actualAmount = engine.getTokenAmountForUsd(weth, usdAmount);
        assertEq(expectedAmount, actualAmount);
    }

    ////////////////////////////////////
    ///   Deposit Collateral Tests   ///
    ////////////////////////////////////

    modifier depositCollateral() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), COLLATERAL_AMOUNT);
        engine.depositCollateral(weth, COLLATERAL_AMOUNT);
        vm.stopPrank();
        _;
    }

    function testDepositCollateralRevertIfCollateralIsZero() public {
        vm.startPrank(USER);

        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
        engine.depositCollateral(weth, 0);

        vm.stopPrank();
    }

    function testRevertIfNotAllowedTokenPassed() public {
        ERC20Mock ranToken = new ERC20Mock();
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NotAllowedToken.selector);
        engine.depositCollateral(address(ranToken), ERC20_STARTING_BALANCE);
        vm.stopPrank();
    }

    function testCanDepositCollateralAndGetAccountInfo() public depositCollateral {
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = engine.getAccountInformation(USER);

        uint256 expectedDscMinted = 0;
        uint256 expectedCollateralDeposited = engine.getTokenAmountForUsd(weth, collateralValueInUsd);

        assertEq(totalDscMinted, expectedDscMinted);
        assertEq(COLLATERAL_AMOUNT, expectedCollateralDeposited);
    }

    ////////////////////////////////////////////////
    ///   Deposit Collateral & Mint DSC Tests   ///
    //////////////////////////////////////////////

    modifier depositCollateralAndMint() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), COLLATERAL_AMOUNT);
        engine.depositCollateralAndMintDsc(weth, COLLATERAL_AMOUNT, AMOUNT_TO_MINT);
        vm.stopPrank();
        _;
    }

    function testRevertsIfMintingDscBreaksHealthFactor() public {
        (, int256 price,,,) = MockV3Aggregator(ethUsdPriceFeed).latestRoundData();
        uint256 amountToMint = (COLLATERAL_AMOUNT * (uint256(price) * 1e10)) / 1e8;
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), COLLATERAL_AMOUNT);
        uint256 expectedHF = engine.calculateHealthFactor(amountToMint, engine.getUsdValue(weth, COLLATERAL_AMOUNT));
        vm.expectRevert(abi.encodeWithSelector(DSCEngine.DSCEngine__BreaksHealthFactor.selector, expectedHF));
        engine.depositCollateralAndMintDsc(weth, COLLATERAL_AMOUNT, amountToMint);
        vm.stopPrank();
    }

    function testCanMintWithDepositedCollateral() public depositCollateralAndMint {
        uint256 balance = dsc.balanceOf(USER);
        assertEq(balance, 100 ether);
    }

    ///////////////////////////
    ///   Mint DSC Tests   ///
    /////////////////////////

    function testRevertsIfDscToMintIsZero() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), COLLATERAL_AMOUNT);
        engine.depositCollateral(weth, COLLATERAL_AMOUNT);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
        engine.mintDsc(0);
        vm.stopPrank();
    }

    function testRevertsIfMintAmountBreaksHealthFactor() public {
        (, int256 price,,,) = MockV3Aggregator(ethUsdPriceFeed).latestRoundData();

        uint256 amountToMint =
            (COLLATERAL_AMOUNT * (uint256(price) * engine.getAdditionalFeedPrecision()) * engine.getPrecision());

        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), COLLATERAL_AMOUNT);
        engine.depositCollateral(weth, COLLATERAL_AMOUNT);

        uint256 expectedHF = engine.calculateHealthFactor(amountToMint, engine.getUsdValue(weth, COLLATERAL_AMOUNT));

        vm.expectRevert(abi.encodeWithSelector(DSCEngine.DSCEngine__BreaksHealthFactor.selector, expectedHF));

        engine.mintDsc(amountToMint);
        vm.stopPrank();
    }

    function testUserCanMintDsc() public depositCollateral {
        vm.startPrank(USER);
        engine.mintDsc(AMOUNT_TO_MINT);
        assertEq(AMOUNT_TO_MINT, dsc.balanceOf(USER));
        vm.stopPrank();
    }

    ///////////////////////////
    ///   Burn DSC Tests   ///
    /////////////////////////

    function testBurnAmountMoreThanZero() public {
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
        engine.burnDsc(0);
        vm.stopPrank();
    }

    function testCanBurnDsc() public depositCollateralAndMint {
        vm.startPrank(USER);
        uint256 expectedDsc = 0;

        dsc.approve(address(engine), AMOUNT_TO_MINT);
        engine.burnDsc(AMOUNT_TO_MINT);
        assertEq(expectedDsc, dsc.balanceOf(USER));
        vm.stopPrank();
    }

    function testCantBurnMoreThanTheyHave() public {
        vm.startPrank(USER);
        vm.expectRevert();
        engine.burnDsc(1);
        vm.stopPrank();
    }

    ////////////////////////////////////
    ///   Redeem Collateral Tests   ///
    //////////////////////////////////

    function testRevertIfRedeemAmountIsZero() public {
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
        engine.redeemCollateral(weth, 0);
        vm.stopPrank();
    }

    function testUserCanRedeemCollateral() public depositCollateral {
        vm.startPrank(USER);
        uint256 startingBalance = engine.getCollateralBalanceOfUser(weth, USER);
        assertEq(startingBalance, COLLATERAL_AMOUNT);
        engine.redeemCollateral(weth, COLLATERAL_AMOUNT);
        uint256 endingBalance = engine.getCollateralBalanceOfUser(weth, USER);
        assertEq(endingBalance, 0);
        vm.stopPrank();
    }

    function testEmitCollateralRedeemedWithCorrectArgs() public depositCollateral {
        vm.expectEmit(true, true, true, true, address(engine));
        emit CollateralRedeemed(USER, USER, weth, COLLATERAL_AMOUNT);
        vm.startPrank(USER);
        engine.redeemCollateral(weth, COLLATERAL_AMOUNT);
        vm.stopPrank();
    }

    /////////////////////////////////////////////
    ///   Redeem Collateral For DSC Tests   ////
    ///////////////////////////////////////////

    function testCantBurnZeroDSC() public depositCollateralAndMint {
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
        engine.redeemCollateralForDsc(weth, 0, AMOUNT_TO_MINT);
        vm.stopPrank();
    }

    function testCanRedeemDepositedCollateral() public depositCollateralAndMint {
        vm.startPrank(USER);
        dsc.approve(address(engine), AMOUNT_TO_MINT);
        engine.redeemCollateralForDsc(weth, COLLATERAL_AMOUNT, AMOUNT_TO_MINT);
        vm.stopPrank();

        uint256 userBalance = dsc.balanceOf(USER);
        assertEq(userBalance, 0);
    }

    //////////////////////////////
    ///   Liquidation Tests   ////
    //////////////////////////////

    function testCantLiquidateUserWithGoodHF() public depositCollateralAndMint {
        ERC20Mock(weth).mint(LIQUIDATOR, DEBT_TO_COVER);

        vm.startPrank(LIQUIDATOR);
        ERC20Mock(weth).approve(address(engine), DEBT_TO_COVER);

        engine.depositCollateralAndMintDsc(weth, DEBT_TO_COVER, AMOUNT_TO_MINT);

        dsc.approve(address(engine), AMOUNT_TO_MINT);

        vm.expectRevert(DSCEngine.DSCEngine__HealthFactorIsOk.selector);
        engine.liquidate(weth, USER, AMOUNT_TO_MINT);
        vm.stopPrank();
    }

    modifier liquidate() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), COLLATERAL_AMOUNT);
        engine.depositCollateralAndMintDsc(weth, COLLATERAL_AMOUNT, AMOUNT_TO_MINT);
        vm.stopPrank();

        MockV3Aggregator(ethUsdPriceFeed).updateAnswer(18e8);

        ERC20Mock(weth).mint(LIQUIDATOR, DEBT_TO_COVER);

        vm.startPrank(LIQUIDATOR);
        ERC20Mock(weth).approve(address(engine), DEBT_TO_COVER);
        engine.depositCollateralAndMintDsc(weth, DEBT_TO_COVER, AMOUNT_TO_MINT);
        dsc.approve(address(engine), AMOUNT_TO_MINT);
        engine.liquidate(weth, USER, AMOUNT_TO_MINT);
        vm.stopPrank();

        _;
    }

    function testLiquidationPayoutIsCorrect() public liquidate {
        uint256 liquidatorBalance = ERC20Mock(weth).balanceOf(LIQUIDATOR);
        uint256 expectedLiquidatorBalance =
            (engine.getTokenAmountForUsd(weth, AMOUNT_TO_MINT)
                + (engine.getTokenAmountForUsd(weth, AMOUNT_TO_MINT)
                    * engine.getLiquidationBonus()
                    / engine.getLiquidationPrecision()));
        assertEq(liquidatorBalance, expectedLiquidatorBalance);
    }

    function testUserStillHasSomeEthAfterLiquidation() public liquidate {
        uint256 userTokenAmountLost =
            (engine.getTokenAmountForUsd(weth, AMOUNT_TO_MINT)
                + (engine.getTokenAmountForUsd(weth, AMOUNT_TO_MINT)
                    * engine.getLiquidationBonus()
                    / engine.getLiquidationPrecision()));

        uint256 tokenAmountInUsd = engine.getUsdValue(weth, userTokenAmountLost);
        uint256 expectedUserCollateralValueInUsd = engine.getUsdValue(weth, COLLATERAL_AMOUNT) - tokenAmountInUsd;

        (, uint256 userCollateralValueInUsd) = engine.getAccountInformation(USER);
        assertEq(userCollateralValueInUsd, expectedUserCollateralValueInUsd);
    }

    function testLiquidatorTakesOnUsersDebt() public liquidate {
        (uint256 liquidatorDscMinted,) = engine.getAccountInformation(LIQUIDATOR);
        assertEq(liquidatorDscMinted, AMOUNT_TO_MINT);
    }

    function testUserHasNoMoreDebt() public liquidate {
        (uint256 userDscMinted,) = engine.getAccountInformation(USER);
        assertEq(userDscMinted, 0);
    }

    /////////////////////////////////
    ///   Getter Function Tests   ///
    /////////////////////////////////

    function testGetCollateralAddresses() public {
        address[] memory collateralAddress = engine.getCollateralAddresses();
        assertEq(weth, collateralAddress[0]);
    }

    function testGetTokenCollateralPriceFeed() public {
        address collateralPriceFeed = engine.getTokenCollateralPriceFeed(weth);
        assertEq(ethUsdPriceFeed, collateralPriceFeed);
    }

    function testGetMinHealthFactor() public {
        uint256 minHF = engine.getMinimumHealthFactor();
        assertEq(minHF, MIN_HEALTH_FACTOR);
    }
}

