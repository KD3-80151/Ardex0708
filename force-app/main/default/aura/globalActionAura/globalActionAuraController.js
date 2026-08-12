({
    doRedirect : function(component, event, helper) {
        window.setTimeout(function() {
            window.location.href = '/lightning/n/Search_Lead'; // Opens in same tab
            $A.get("e.force:closeQuickAction").fire();
        }, 100); // Delay to allow the quick action to close
    }
})