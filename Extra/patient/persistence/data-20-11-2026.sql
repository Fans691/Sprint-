create database db_patient owner fans;

grant all privileges on db_patient to fans;

use db_patient;

create table patient(
    id int primary key auto_increment,
    name varchar(100) not null,
    age int not null,
    gender varchar(10) not null,
    address varchar(255),
    phone_number varchar(15),
    email varchar(100),
    medical_history text
);

    