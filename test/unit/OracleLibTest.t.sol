//SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {MockV3Aggregator} from "../mocks/MockV3Aggregator.sol";
import {Test} from "forge-std/Test.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {OracleLib} from "../../src/libraries/OracleLib.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";

contract OracleLibTest is Test {
    MockV3Aggregator public aggregator;

    function setUp() external {
        aggregator = new MockV3Aggregator(8, 2000 ether);
    }

    function testGetTimeout() public {
        uint256 expectedTimeout = 3 hours;
        assertEq(OracleLib.getTimeOut(), expectedTimeout);
    }

    function testStaleCheckLatestRoundData() public {
        vm.warp(block.timestamp + 3 hours + 1 seconds);
        vm.roll(block.number + 1);
        vm.expectRevert(OracleLib.OracleLib__StalePriceCheck.selector);

        OracleLib.staleCheckLatestRoundData(AggregatorV3Interface(address(aggregator)));
    }
}
