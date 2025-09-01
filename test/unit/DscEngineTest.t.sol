// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {DeployDsc} from "../../script/DeployDsc.d.sol";
import {ERC20Mock} from "openzeppelin-contracts/contracts/mocks/token/ERC20Mock.sol";

contract TestDscEngine is Test {
    DeployDsc deployDsc;
    DecentralizedStableCoin dscToken;
    DSCEngine engine;
    HelperConfig config;
    address user1 = makeAddr("user");
    address public ethUsdPriceFeed;
    address public btcUsdPriceFeed;
    address public weth;
    address public wbtc;
    uint256 public deployerKey;

    function setUp() external {
        deployDsc = new DeployDsc();
        (dscToken, engine, config) = deployDsc.run();
        (ethUsdPriceFeed, btcUsdPriceFeed,weth, wbtc,  deployerKey) = config.activeNetwork();
        if (block.chainid == 31337) {
            vm.deal(user1, 100 ether);
        }
        ERC20Mock(weth).mint(user1, 100e18);
        ERC20Mock(wbtc).mint(user1, 100e18);
    }

    function testGetUsdValue() external view {
        uint256 ethValue = engine.getUsdValue(weth, 12e18);
        uint256 btcValue = engine.getUsdValue(wbtc, 12);
        console.log(ethValue);
        console.log(btcValue);
        require(ethValue == 1000e18 * 12);
        require(btcValue == 2000 * 12);
    }

    function testDepositeCollateral() external {
        console.log(ERC20Mock(weth).balanceOf(user1));
        console.log("user1: ",user1);
        vm.startPrank(user1);
        ERC20Mock(weth).approve(address(engine), 10 ether);
        engine.depositeCollateral(weth, 1 ether);
        uint256 collateralUsdValue = engine.getAccountCollateralValueInUsd(user1);
        vm.stopPrank();
        require(collateralUsdValue == 1000e18);
    }
    function testDepositeCollateralAndMintDsc() external {
        vm.startPrank(user1);
        ERC20Mock(weth).approve(address(engine), 10 ether);
        engine.depositeCollateralAndMintDsc(weth,1 ether, 500e18);
        uint256 userDscAmount = engine.getDscAmount(user1);
        vm.stopPrank();
        console.log("health factor: ", engine.getHealthFactor(user1));
        assertEq(userDscAmount, 500e18);
    }
}
