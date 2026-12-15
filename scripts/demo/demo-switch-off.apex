// DEMO SWITCH-OFF: deactivates the three demo logins and the demo portal customers' access.
// It does NOT delete anything. To bring the demo back, set the users active again.
//
//   sf apex run -f scripts/demo/demo-switch-off.apex -o autocare
//
// Also close the public booking page (Setup > Sites > Book AutoCare > Deactivate),
// or run: sf project deploy start --source-dir <a copy of the site with active=false>
Boolean doDeactivate = false;   // change to true, then run

List<User> users = [SELECT Id, Username, IsActive FROM User WHERE Username LIKE 'demo.%@autocare.demo' AND IsActive = true];
System.debug('DEMO SWITCH-OFF would deactivate ' + users.size() + ' users: ' + users);
if (doDeactivate) {
    for (User u : users) { u.IsActive = false; }
    update users;
    System.debug('DEMO SWITCH-OFF: users deactivated');
}
