// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";

contract IntentLayer is AccessControl{
    enum IntentStatus{PENDING, EXECUTING, COMPLETED, FAILED}

    struct Intent{
        bytes32 id;
        address user;
        string description;
        bytes data;
        uint256 reward;
        address solver;
        IntentStatus status;
        uint256 createdAt;
    }

    mapping(bytes32 => Intent) public intents;
    mapping(address => bytes32[]) public userIntents;
    mapping(address => bytes32[]) public solverIntents;

    event IntentCreated(bytes32 indexed id, address user, string description, uint256 reward);
    event IntentSolved(bytes32 indexed id, address solver);
    event IntentCompleted(bytes32 indexed id);
    event IntentFailed(bytes32 indexed id, string reason);

    bytes32 public constant SOLVER_ROLE = keccak256("SOLVER_ROLE");

    constructor(address admin){
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(SOLVER_ROLE, admin);
    }

    function createIntent(string calldata _description, bytes calldata _data, uint256 _reward) external payable returns(bytes32){
        require(msg.value >= _reward, "Insufficient reward");
        bytes32 id = keccak256(abi.encodePacked(msg.sender, _description, block.timestamp));
        intents[id] = Intent({
            id: id,
            user: msg.sender,
            description: _description,
            data: _data,
            reward: _reward,
            solver: address(0),
            status: IntentStatus.PENDING,
            createdAt: block.timestamp
        });
        userIntents[msg.sender].push(id);
        emit IntentCreated(id, msg.sender, _description, _reward);
        return id;
    }

    function solveIntent(bytes32 _id) external onlyRole(SOLVER_ROLE){
        Intent storage intent = intents[_id];
        require(intent.status == IntentStatus.PENDING, "Not pending");
        intent.solver = msg.sender;
        intent.status = IntentStatus.EXECUTING;
        solverIntents[msg.sender].push(_id);
        emit IntentSolved(_id, msg.sender);
    }

    function completeIntent(bytes32 _id) external{
        Intent storage intent = intents[_id];
        require(intent.solver == msg.sender, "Not solver");
        require(intent.status == IntentStatus.EXECUTING, "Not executing");
        intent.status = IntentStatus.COMPLETED;
        payable(msg.sender).transfer(intent.reward);
        emit IntentCompleted(_id);
    }

    function failIntent(bytes32 _id, string calldata _reason) external{
        Intent storage intent = intents[_id];
        require(intent.status == IntentStatus.EXECUTING, "Not executing");
        intent.status = IntentStatus.FAILED;
        payable(intent.user).transfer(intent.reward);
        emit IntentFailed(_id, _reason);
    }

    function getUserIntents(address _user) external view returns(bytes32[] memory){
        return userIntents[_user];
    }
}
