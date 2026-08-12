import { LightningElement,api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class DmsPortalAccounts extends NavigationMixin(LightningElement) {
    @api loggedAccount;
    @api loggedUser;

    // connectedCallback() {
    //     this[NavigationMixin.Navigate]({
    //         type: 'standard__objectPage',
    //         attributes: {
    //             objectApiName: 'Account',
    //             actionName: 'home'
    //         }
    //     });
    // }

    connectedCallback() {
        this[NavigationMixin.GenerateUrl]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: 'Account',
                actionName: 'home'
            }
        }).then((url) => {
            const baseUrl = window.location.origin;
            const fullUrl = url.startsWith('http') ? url : `${baseUrl}${url}`;
            window.open(fullUrl, '_blank');
        });
    }
}