// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity 0.8.20;

import {ERC20Burnable, ERC20} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
/**
 * @title Decentralized Stable Coin
 * @author Aditya
 * @notice
 */

contract DecentralizedStableCoin is ERC20Burnable, Ownable {
    error DecentralizedStableCoin__MustBeMoreThanZero(uint256 _amount);
    error DecentralizedStableCoin__BurnAountExceedsBalance();
    error DecentralizedStableCoin__NotMintOnZeroAddress();

    constructor() ERC20("DecentralizedStableCoin", "DST") Ownable(msg.sender) {}

    function burn(uint256 _amount) public override {
        uint256 balance = balanceOf(msg.sender);
        if (_amount <= 0) revert DecentralizedStableCoin__MustBeMoreThanZero(_amount);

        if (balance < _amount) revert DecentralizedStableCoin__BurnAountExceedsBalance();

        super.burn(_amount);
    }

    function mint(address _to, uint256 _amount) external onlyOwner returns (bool) {
        if (_to == address(0)) revert DecentralizedStableCoin__NotMintOnZeroAddress();
        if (_amount <= 0) revert DecentralizedStableCoin__MustBeMoreThanZero(_amount);
        _mint(_to, _amount);
        return true;
    }
}
