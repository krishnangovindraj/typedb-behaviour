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
    When create user group 'ug-create-analysts'
    Then get all user groups contains: ug-create-analysts
    Then get all user groups does not contain: ug-create-developers

    When create user group 'ug-create-developers'
    Then get all user groups contains: ug-create-analysts
    Then get all user groups contains: ug-create-developers

    When delete user group 'ug-create-analysts'
    Then get all user groups does not contain: ug-create-analysts
    Then get all user groups contains: ug-create-developers


  Scenario: Creating the same user group twice fails
    Given create user group 'ug-create-twice'
    Then create user group 'ug-create-twice'; fails with a message containing: "User group already exists"


  Scenario: Deleting a non-existent user group fails
    Then delete user group 'nonexistent'; fails with a message containing: "User group not found"


  # --- Group membership ---

  Scenario: Users can be added to and removed from user groups
    Given create user with username 'ug-member-alice', password 'password'
    Given create user with username 'ug-member-bob', password 'password'
    Given create user group 'ug-member-analysts'

    When add user 'ug-member-alice' to user group 'ug-member-analysts'
    Then get members of user group 'ug-member-analysts' contains: ug-member-alice
    Then get members of user group 'ug-member-analysts' does not contain: ug-member-bob
    Then get user groups of user 'ug-member-alice' contains: ug-member-analysts
    Then get user groups of user 'ug-member-bob' does not contain: ug-member-analysts

    When add user 'ug-member-bob' to user group 'ug-member-analysts'
    Then get members of user group 'ug-member-analysts' contains: ug-member-alice
    Then get members of user group 'ug-member-analysts' contains: ug-member-bob

    When remove user 'ug-member-alice' from user group 'ug-member-analysts'
    Then get members of user group 'ug-member-analysts' does not contain: ug-member-alice
    Then get members of user group 'ug-member-analysts' contains: ug-member-bob


  Scenario: Adding a user to a group they already belong to is idempotent
    Given create user with username 'ug-idempotent-user', password 'password'
    Given create user group 'ug-idempotent-group'
    Given add user 'ug-idempotent-user' to user group 'ug-idempotent-group'

    When add user 'ug-idempotent-user' to user group 'ug-idempotent-group'
    Then get members of user group 'ug-idempotent-group' contains: ug-idempotent-user


  Scenario: Removing a user from a group they do not belong to fails
    Given create user with username 'ug-remove-non-member-user', password 'password'
    Given create user group 'ug-remove-non-member-group'

    Then remove user 'ug-remove-non-member-user' from user group 'ug-remove-non-member-group'; fails with a message containing: "User is not a member of the group"


  Scenario: Adding a non-existent user to a group fails
    Given create user group 'ug-remove-non-existent-group'
    Then add user 'nonexistent' to user group 'ug-remove-non-existent-group'; fails with a message containing: "User not found"


  Scenario: Adding a user to a non-existent group fails
    Given create user with username 'ug-remove-non-existent-user', password 'password'
    Then add user 'ug-remove-non-existent-user' to user group 'nonexistent'; fails with a message containing: "User group not found"


  Scenario: A user can belong to multiple groups simultaneously
    Given create user with username 'ug-multiple-alice', password 'password'
    Given create user group 'ug-multiple-analysts'
    Given create user group 'ug-multiple-developers'

    When add user 'ug-multiple-alice' to user group 'ug-multiple-analysts'
    When add user 'ug-multiple-alice' to user group 'ug-multiple-developers'
    Then get members of user group 'ug-multiple-analysts' contains: ug-multiple-alice
    Then get members of user group 'ug-multiple-developers' contains: ug-multiple-alice
    Then get user groups of user 'ug-multiple-alice' contains: ug-multiple-analysts
    Then get user groups of user 'ug-multiple-alice' contains: ug-multiple-developers


  # --- Permissions granted to a group are effective for its members ---

  Scenario: A group member inherits the manage-databases system permission; a non-member does not
    Given connection create database: typedb
    Given create user with username 'ug-mdb-user-yes', password 'password'
    Given create user with username 'ug-mdb-user-no', password 'password'
    Given create user group 'ug-mdb-admins'
    Given add user 'ug-mdb-user-yes' to user group 'ug-mdb-admins'
    Given grant user group 'ug-mdb-admins' permission: manage-databases
    Given connection closes

    Given connection opens with username 'ug-mdb-user-no', password 'password'
    Then connection create database: no-db; fails with a message containing: "The user 'ug-mdb-user-no' is not permitted to perform this operation"
    Given connection closes

    Given connection opens with username 'ug-mdb-user-yes', password 'password'
    Then connection create database: yes-db
    Then connection delete database: yes-db
    Given connection closes


  Scenario: A group member inherits the transaction-read database permission; a non-member does not
    Given connection create database: mydb
    Given create user with username 'ug-tr-user-yes', password 'password'
    Given create user with username 'ug-tr-user-no', password 'password'
    Given create user group 'ug-tr-readers'
    Given add user 'ug-tr-user-yes' to user group 'ug-tr-readers'
    Given grant user group 'ug-tr-readers' permission: transaction-read:mydb

    Given connection open schema transaction for database: mydb
    Given typeql schema query
      """
      define entity dummy;
      """
    Given transaction commits
    Given connection closes

    Given connection opens with username 'ug-tr-user-no', password 'password'
    Then connection open read transaction for database: mydb; fails with a message containing: "The user 'ug-tr-user-no' is not permitted to perform this operation"
    Given connection closes

    Given connection opens with username 'ug-tr-user-yes', password 'password'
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
    Given create user with username 'ug-removal-alice', password 'password'
    Given create user group 'ug-removal-readers'
    Given add user 'ug-removal-alice' to user group 'ug-removal-readers'
    Given grant user group 'ug-removal-readers' permission: transaction-read:mydb

    Given connection open schema transaction for database: mydb
    Given typeql schema query
      """
      define entity dummy;
      """
    Given transaction commits
    Given connection closes

    Given connection opens with username 'ug-removal-alice', password 'password'
    Then connection open read transaction for database: mydb
    Then transaction closes
    Given connection closes

    Given connection opens with default authentication
    When remove user 'ug-removal-alice' from user group 'ug-removal-readers'
    Given connection closes

    Given connection opens with username 'ug-removal-alice', password 'password'
    Then connection open read transaction for database: mydb; fails with a message containing: "The user 'ug-removal-alice' is not permitted to perform this operation"
    Given connection closes
