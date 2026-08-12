import { LightningElement,api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class DmsPortalLeads extends NavigationMixin(LightningElement) {

    @api loggedAccount;
    @api loggedUser;

    // connectedCallback() {
    //     this[NavigationMixin.Navigate]({
    //         type: 'standard__objectPage',
    //         attributes: {
    //             objectApiName: 'Lead',
    //             actionName: 'home'
    //         }
    //     });
    // }

    connectedCallback() {
        this[NavigationMixin.GenerateUrl]({
            type: 'standard__objectPage',
            attributes: {
                objectApiName: 'Lead',
                actionName: 'home'
            }
        }).then((url) => {
            const baseUrl = window.location.origin;
            const fullUrl = url.startsWith('http') ? url : `${baseUrl}${url}`;
            window.open(fullUrl, '_blank');
        });
    }
}