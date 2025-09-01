// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity 0.8.20;


import {Script} from "forge-std/Script.sol";
import {DecentralizedStableCoin} from "../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../src/DSCEngine.sol";
import {HelperConfig} from "./HelperConfig.s.sol";

contract DeployDsc is Script {
    DecentralizedStableCoin dscToken;
    DSCEngine engine;
    HelperConfig config;
    address[] public  priceFeedAddresses;
    address[] public  tokenAddresses;

    function run() external returns(DecentralizedStableCoin,DSCEngine, HelperConfig) {
        config = new HelperConfig();
        (address wethPriceFeed,address wbtcPriceFeed,address weth,address wbtc,uint256 defaultKey) = config.activeNetwork();
        priceFeedAddresses = [wethPriceFeed,wbtcPriceFeed];
        tokenAddresses = [weth,wbtc];

        vm.startBroadcast(defaultKey);
        dscToken = new DecentralizedStableCoin();

        engine = new DSCEngine(tokenAddresses,priceFeedAddresses,address(dscToken));
        dscToken.transferOwnership(address(engine));
        vm.stopBroadcast();

        return (dscToken, engine, config);
    }

}