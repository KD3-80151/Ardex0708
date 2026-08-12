import { LightningElement, wire, track, api } from 'lwc';
import { loadStyle } from 'lightning/platformResourceLoader';
import bootstrapCSS from '@salesforce/resourceUrl/Bootstrap';
import personProfile from '@salesforce/resourceUrl/personProfile';

export default class DmsPortalHeading extends LightningElement {
    @track personProfile = personProfile;
    @track profileUrl = '';
    @track _profilePicId;
    @api get profilePicId() {
        return profilePicId
    }
    set profilePicId(value) {
        debugger;
        this._profilePicId = value;
        this.profileUrl = '/sfc/servlet.shepherd/version/download/' + value;
    };

    connectedCallback() {
        loadStyle(this, bootstrapCSS + '/bootstrap-5.3.5-dist/css/bootstrap.min.css')
        .then(() => {
            console.log('Bootstrap CSS loaded');
        })
        .catch((error) => {
            console.error('Error loading Bootstrap CSS:', error);
        });
    }

    openComponent(event) {
        debugger;
        const compName = event.currentTarget.getAttribute('data-id');
        this.dispatchEvent(new CustomEvent('opencomponent', {
            detail: {
                component: compName
            }
        }));
    }

    handleSearch(event) {
        debugger;
        this.dispatchEvent(new CustomEvent('search', {
            detail: {
                value: event.target.value
            }
        }));
    }
}