# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

#noinspection CucumberUndefinedStep

Feature: User groups

  Background:
    Given typedb starts
    Given connection opens with default authentication
    Given connection is open: true
    Given connection has 0 databases


  # --- Creating and deleting groups ---

  Scenario: User groups can be created and deleted
    When create user group 'analysts'
    Then get all user groups contains: analysts
    Then get all user groups does not contain: developers

    When create user group 'developers'
    Then get all user groups contains: analysts
    Then get all user groups contains: developers

    When delete user group 'analysts'
    Then get all user groups does not contain: analysts
    Then get all user groups contains: developers


  Scenario: Creating the same user group twice fails
    Given create user group 'analysts'
    Then create user group 'analysts'; fails with a message containing: "User group already exists"


  Scenario: Deleting a non-existent user group fails
    Then delete user group 'nonexistent'; fails with a message containing: "User group not found"


  # --- Group membership ---

  Scenario: Users can be added to and removed from user groups
    Given create user with username 'alice', password 'password'
    Given create user with username 'bob', password 'password'
    Given create user group 'analysts'

    When add user 'alice' to user group 'analysts'
    Then get members of user group 'analysts' contains: alice
    Then get members of user group 'analysts' does not contain: bob
    Then get user groups of user 'alice' contains: analysts
    Then get user groups of user 'bob' does not contain: analysts

    When add user 'bob' to user group 'analysts'
    Then get members of user group 'analysts' contains: alice
    Then get members of user group 'analysts' contains: bob

    When remove user 'alice' from user group 'analysts'
    Then get members of user group 'analysts' does not contain: alice
    Then get members of user group 'analysts' contains: bob


  Scenario: Adding a user to a group they already belong to is idempotent
    Given create user with username 'alice', password 'password'
    Given create user group 'analysts'
    Given add user 'alice' to user group 'analysts'

    When add user 'alice' to user group 'analysts'
    Then get members of user group 'analysts' contains: alice


  Scenario: Removing a user from a group they do not belong to fails
    Given create user with username 'alice', password 'password'
    Given create user group 'analysts'

    Then remove user 'alice' from user group 'analysts'; fails with a message containing: "User is not a member of the group"


  Scenario: Adding a non-existent user to a group fails
    Given create user group 'analysts'
    Then add user 'nonexistent' to user group 'analysts'; fails with a message containing: "User not found"


  Scenario: Adding a user to a non-existent group fails
    Given create user with username 'alice', password 'password'
    Then add user 'alice' to user group 'nonexistent'; fails with a message containing: "User group not found"


  Scenario: A user can belong to multiple groups simultaneously
    Given create user with username 'alice', password 'password'
    Given create user group 'analysts'
    Given create user group 'developers'

    When add user 'alice' to user group 'analysts'
    When add user 'alice' to user group 'developers'
    Then get members of user group 'analysts' contains: alice
    Then get members of user group 'developers' contains: alice
    Then get user groups of user 'alice' contains: analysts
    Then get user groups of user 'alice' contains: developers


  # --- Permissions granted to a group are effective for its members ---

  Scenario: A group member inherits the manage-databases system permission; a non-member does not
    Given connection create database: typedb
    Given create user with username 'user-grp-mdb-yes', password 'password'
    Given create user with username 'user-grp-mdb-no', password 'password'
    Given create user group 'admins'
    Given add user 'user-grp-mdb-yes' to user group 'admins'
    Given grant user group 'admins' permission: manage-databases
    Given connection closes

    Given connection opens with username 'user-grp-mdb-no', password 'password'
    Then connection create database: no-db; fails with a message containing: "The user 'user-grp-mdb-no' is not permitted to perform this operation"
    Given connection closes

    Given connection opens with username 'user-grp-mdb-yes', password 'password'
    Then connection create database: yes-db
    Then connection delete database: yes-db
    Given connection closes


  Scenario: A group member inherits the transaction-read database permission; a non-member does not
    Given connection create database: mydb
    Given create user with username 'user-grp-tr-yes', password 'password'
    Given create user with username 'user-grp-tr-no', password 'password'
    Given create user group 'readers'
    Given add user 'user-grp-tr-yes' to user group 'readers'
    Given grant user group 'readers' permission: transaction-read:mydb

    Given connection open schema transaction for database: mydb
    Given typeql schema query
      """
      define entity dummy;
      """
    Given transaction commits
    Given connection closes

    Given connection opens with username 'user-grp-tr-no', password 'password'
    Then connection open read transaction for database: mydb; fails with a message containing: "The user 'user-grp-tr-no' is not permitted to perform this operation"
    Given connection closes

    Given connection opens with username 'user-grp-tr-yes', password 'password'
    Then connection open read transaction for database: mydb
    Then get answers of typeql read query
      """
      match let $x = 1;
      """
    Then answer size is: 1
    Then transaction closes
    Given connection closes


  Scenario: A user loses inherited permissions when removed from the group
    Given connection create database: mydb
    Given create user with username 'alice', password 'password'
    Given create user group 'readers'
    Given add user 'alice' to user group 'readers'
    Given grant user group 'readers' permission: transaction-read:mydb

    Given connection open schema transaction for database: mydb
    Given typeql schema query
      """
      define entity dummy;
      """
    Given transaction commits
    Given connection closes

    Given connection opens with username 'alice', password 'password'
    Then connection open read transaction for database: mydb
    Then transaction closes
    Given connection closes

    Given connection opens with default authentication
    When remove user 'alice' from user group 'readers'
    Given connection closes

    Given connection opens with username 'alice', password 'password'
    Then connection open read transaction for database: mydb; fails with a message containing: "The user 'alice' is not permitted to perform this operation"
    Given connection closes
