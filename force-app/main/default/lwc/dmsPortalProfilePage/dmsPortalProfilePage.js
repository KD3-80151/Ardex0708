import { LightningElement, wire, track, api } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import bootstrapCSS from '@salesforce/resourceUrl/Bootstrap';
// import communityBasePath from '@salesforce/community/basePath';
import Portal_URL from "@salesforce/label/c.Portal_URL";

export default class DmsPortalProfilePage extends LightningElement {
    @api user;
    @track editable = true;

    connectedCallback() {
        loadStyle(this, bootstrapCSS + '/bootstrap-5.3.5-dist/css/bootstrap.min.css')
        .then(() => {
            console.log('Bootstrap CSS loaded');
        })
        .catch((error) => {
            console.error('Error loading Bootstrap CSS:', error);
        });
    }

    handleChangePassword() {
        console.log('Change Password clicked');
    }

    handleEdit() {
        this.editable = false;
    }

    handleSave() {
        this.editable = true;
    }

    handleLogout() {
        debugger;
        window.location.href = Portal_URL + '/secur/logout.jsp';
    }
}