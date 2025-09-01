// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity 0.8.20;

import {DecentralizedStableCoin} from "./DecentralizedStableCoin.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";
import {console} from "forge-std/Test.sol";

/**
 * @title DSCEngine
 * @author  Aditya
 * @notice This system is designed to be as minimal as possible. and have the tokens maintain a 1 token == $1 peg.
 */
contract DSCEngine is ReentrancyGuard {
    //----------------------Errors----------------------//
    error DSCEngine__amountMustBeGreaterThanZero();
    error DSCEngine__TokenNotAllowed();
    error DSCEngine__LengthNotMatched();
    error DSCEngine__BeaksHealthFactor(uint256 userHealthFactor);
    error DSCEngine__DepositeCollateralsFailed();
    error DSCEngine__MintFailed();

    //----------------- State Variables ----------------//

    DecentralizedStableCoin private immutable i_stableCoin;
    uint256 private constant ADDITIONAL_FEED_PRECISION = 1e10;
    uint256 private constant PRECISION = 1e18;
    uint256 private constant LIQUIDATING_THRESHOLD = 50;
    uint256 private constant LIQUIDATION_PRECISION = 100;
    uint256 private constant MIN_HEALTH_FACTOR = 1e18;

    mapping(address token => address priceFeed) private s_priceFeeds;
    mapping(address user => mapping(address token => uint256 amount)) private s_collateralDeposited;
    mapping(address user => uint256 amountDscMinted) private s_amountDscMinted;
    address[] private s_collateralTokens;
    //--------------------- Events ---------------------//

    event CollateralDeposited(address indexed user, address indexed token, uint256 indexed amount);

    //-------------------- Modifiers -------------------//

    modifier moreThenZero(uint256 amount) {
        if (amount <= 0) revert DSCEngine__amountMustBeGreaterThanZero();
        _;
    }

    modifier isAllowedToken(address token) {
        if (s_priceFeeds[token] == address(0)) revert DSCEngine__TokenNotAllowed();
        _;
    }

    //---------------Functions---------------//

    constructor(address[] memory tokenAddress, address[] memory priceFeedAddress, address stableCoinAddress) {
        if (tokenAddress.length != priceFeedAddress.length) revert DSCEngine__LengthNotMatched();
        i_stableCoin = DecentralizedStableCoin(stableCoinAddress);

        for (uint256 i = 0; i < tokenAddress.length; i++) {
            s_priceFeeds[tokenAddress[i]] = priceFeedAddress[i];
            s_collateralTokens.push(tokenAddress[i]);
        }
    }

    //----------External Functions-----------//

    function depositeCollateralAndMintDsc(
        address tokenCollateralAddress,
        uint256 amountCollateral,
        uint256 amountDscToMint
    ) external {
        depositeCollateral(tokenCollateralAddress, amountCollateral);
        mintDsc(amountDscToMint);
    }

    /**
     * @param tokenCollateralAddress The address of the collateral token
     * @param amountCollateral  The amount of the collateral token to be deposited
     *
     */
    function depositeCollateral(address tokenCollateralAddress, uint256 amountCollateral)
        public
        moreThenZero(amountCollateral)
        isAllowedToken(tokenCollateralAddress)
        nonReentrant
    {
        s_collateralDeposited[msg.sender][tokenCollateralAddress] += amountCollateral;
        emit CollateralDeposited(msg.sender, tokenCollateralAddress, amountCollateral);
        bool success = IERC20(tokenCollateralAddress).transferFrom(msg.sender, address(this), amountCollateral);

        if (!success) revert DSCEngine__DepositeCollateralsFailed();
    }

    function redeemCollateralForDsc() external {}

    function redeemCollateral() external {}
    /**
     * 
     * @param amountDscToMint The amount of DSC to mint
     * @notice This function will mint DSC to the user if the user has enough collateral deposited and the health factor is above the minimum threshold!
     * @notice make sure amount will be in 1e18 format!
     */
    function mintDsc(uint256 amountDscToMint) public moreThenZero(amountDscToMint) nonReentrant {
        s_amountDscMinted[msg.sender] += amountDscToMint;
        //if they mint too much we have to revert them
        _revertIfHealthFactorIsBroken(msg.sender);

        bool success = i_stableCoin.mint(msg.sender, amountDscToMint);
        if (!success) revert DSCEngine__MintFailed();
    }

    function burnDsc() external {}
    function liquidate() external {}
    function getHealthFactor(address user) external view returns(uint256) {
        return _healthFactor(user) / 1e18;
    }

    //----------External Functions-----------//
    function _revertIfHealthFactorIsBroken(address user) internal view {
        uint256 userHealthFactor = _healthFactor(user);
        console.log("userHealthFactor: ", userHealthFactor);
        if (userHealthFactor < MIN_HEALTH_FACTOR) revert DSCEngine__BeaksHealthFactor(userHealthFactor);
    }

    function _getAccountInfo(address user)
        internal
        view
        returns (uint256 totalDscMinted, uint256 totalCollateralValueInUsd)
    {
        totalDscMinted = s_amountDscMinted[user];
        totalCollateralValueInUsd = getAccountCollateralValueInUsd(user);
        console.log("totalDscMinted: ", totalDscMinted);
        console.log("totalCollateralValueInUsd: ", totalCollateralValueInUsd);
    }

    function _healthFactor(address user) internal view returns (uint256 healthFactor) {
        (uint256 totalDscMinted, uint256 totalCollateralValueInUsd) = _getAccountInfo(user);
        uint256 collateralAdjustedForThreshold =
            (totalCollateralValueInUsd * LIQUIDATING_THRESHOLD) / LIQUIDATION_PRECISION;
        return (collateralAdjustedForThreshold * PRECISION) / totalDscMinted;
    }

    function getAccountCollateralValueInUsd(address user) public view returns (uint256 totalCollateralValueInUsed) {
        for (uint256 i = 0; i < s_collateralTokens.length; i++) {
            address token = s_collateralTokens[i];
            uint256 amount = s_collateralDeposited[user][token];
            totalCollateralValueInUsed += getUsdValue(token, amount);
        }
        return totalCollateralValueInUsed;
    }

    function getUsdValue(address token, uint256 amount) public view returns (uint256 value) {
        AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[token]);
        (, int256 price,,,) = priceFeed.latestRoundData();
        console.log("price getUsd: ", ((uint256(price) * ADDITIONAL_FEED_PRECISION) * amount) / PRECISION);
        return ((uint256(price) * ADDITIONAL_FEED_PRECISION) * amount) / PRECISION;
    }

    function getDscAmount(address user) public view returns (uint256 amount) {
        return s_amountDscMinted[user];
    }
}
